/**
 * This Source Code Form is subject to the terms of the Mozilla Public License,
 * v. 2.0. If a copy of the MPL was not distributed with this file, You can
 * obtain one at http://mozilla.org/MPL/2.0/. OpenMRS is also distributed under
 * the terms of the Healthcare Disclaimer located at http://openmrs.org/license.
 *
 * Copyright (C) OpenMRS Inc. OpenMRS is a registered trademark and the OpenMRS
 * graphic logo is a trademark of OpenMRS Inc.
 */
package org.openmrs.module.icdhelper.fragment.controller;

import java.util.ArrayList;
import java.util.List;

import org.apache.commons.logging.Log;
import org.apache.commons.logging.LogFactory;
import org.openmrs.api.context.Context;
import org.openmrs.module.ModuleException;
import org.openmrs.module.icdhelper.api.ICDHelperService;
import org.openmrs.module.icdhelper.api.ICDSearchResult;
import org.openmrs.ui.framework.SimpleObject;
import org.springframework.web.bind.annotation.RequestParam;

/**
 * Fragment actions used by the ICD Helper page to add a code typed by the user ("add another code")
 * without re-running the prediction models.
 * <p>
 * Called from the browser at {@code icdhelper/codeLookup/lookup.action?code=...}, it returns JSON
 * with the code, its ICD-10-CM description, and the CIEL concept it was linked to, resolved by
 * {@link ICDHelperService#lookupICD10Code} exactly like the model suggestions.
 * </p>
 */
public class CodeLookupFragmentController {
	
	protected final Log log = LogFactory.getLog(getClass());
	
	/** Lazily initialized; replaceable via {@link #setICDHelperService} for testing. */
	ICDHelperService icdHelperService;
	
	private ICDHelperService getICDHelperService() {
		if (icdHelperService == null) {
			icdHelperService = Context.getService(ICDHelperService.class);
		}
		return icdHelperService;
	}
	
	/** Setter for dependency injection in tests. */
	public void setICDHelperService(ICDHelperService icdHelperService) {
		this.icdHelperService = icdHelperService;
	}
	
	/**
	 * @param code the code typed by the user, with or without the dot
	 * @return a JSON object with {@code found=false} and an {@code error} message, or
	 *         {@code found=true} with {@code icdCode}, {@code description}, {@code mappingType},
	 *         {@code conceptUuid} and {@code conceptName} (null when there is no CIEL mapping)
	 */
	public SimpleObject lookup(@RequestParam(value = "code", required = false) String code) {
		SimpleObject response = new SimpleObject();
		if (code == null || code.trim().isEmpty()) {
			response.put("found", false);
			response.put("error", "Type an ICD-10-CM code.");
			return response;
		}
		
		ICDSearchResult result;
		try {
			result = getICDHelperService().lookupICD10Code(code);
		}
		catch (IllegalStateException e) {
			log.error("Code lookup error: " + e.getMessage());
			response.put("found", false);
			response.put("error", "The code list is not loaded yet, please try again in a moment.");
			return response;
		}
		
		if (result == null) {
			response.put("found", false);
			response.put("error", "'" + code.trim() + "' is not a valid ICD-10-CM code.");
			return response;
		}
		
		response.put("found", true);
		putResult(response, result);
		return response;
	}
	
	/** Maximum number of suggestions shown for a selection (the model returns 20). */
	static final int MAX_SELECTION_RESULTS = 10;
	
	/**
	 * Same threshold as {@code ICDHelperServiceImpl}: longer text is analysed by the full-note
	 * model.
	 */
	static final int LONG_SELECTION_LENGTH = 1000;
	
	/**
	 * Predicts ICD-10-CM codes for the text the user highlighted in the note, with SapBERT (or the
	 * full-note model if the selection is long, as in {@link ICDHelperService}).
	 * 
	 * @param text the highlighted text
	 * @return a JSON object with {@code error} (a message) or with {@code results}, the best
	 *         {@value #MAX_SELECTION_RESULTS} suggestions in ranking order, each with
	 *         {@code icdCode}, {@code description}, {@code mappingType}, {@code conceptUuid} and
	 *         {@code conceptName}, and {@code longSelection}
	 */
	public SimpleObject predictSelection(@RequestParam(value = "text", required = false) String text) {
		SimpleObject response = new SimpleObject();
		String selection = text == null ? "" : text.trim();
		if (selection.length() < 3) {
			response.put("error", "Highlight at least a few characters of the note.");
			return response;
		}
		if (selection.length() > 20000) {
			response.put("error", "The selection is too long for the AI model.");
			return response;
		}
		
		List<ICDSearchResult> predictions;
		try {
			predictions = getICDHelperService().getPredictionsFromNote(selection, "selection");
		}
		catch (ModuleException e) {
			log.error("Selection prediction error: " + e.getMessage());
			response.put("error", "Failed ONNX inference (ModuleException). Details in logs.");
			return response;
		}
		catch (IllegalStateException e) {
			log.error("Selection prediction error: " + e.getMessage());
			response.put("error", "The models are not ready yet, please try again in a moment.");
			return response;
		}
		catch (IllegalArgumentException e) {
			log.error("Selection prediction error: " + e.getMessage());
			response.put("error", "Bad arguments sent to prediction service.");
			return response;
		}
		
		List<SimpleObject> results = new ArrayList<SimpleObject>();
		for (ICDSearchResult prediction : predictions) {
			if (results.size() >= MAX_SELECTION_RESULTS) {
				break;
			}
			SimpleObject item = new SimpleObject();
			putResult(item, prediction);
			results.add(item);
		}
		response.put("results", results);
		response.put("longSelection", selection.length() >= LONG_SELECTION_LENGTH);
		return response;
	}
	
	/** Writes the code, description, mapping type and CIEL concept of a result into a JSON object. */
	private void putResult(SimpleObject target, ICDSearchResult result) {
		target.put("icdCode", result.getIcdCode());
		target.put("description", result.getDescription());
		target.put("mappingType", result.getMappingType());
		target.put("conceptUuid", result.getConcept() != null ? result.getConcept().getUuid() : null);
		target.put("conceptName", result.getConcept() != null && result.getConcept().getName() != null ? result.getConcept()
		        .getName().getName() : null);
	}
}
