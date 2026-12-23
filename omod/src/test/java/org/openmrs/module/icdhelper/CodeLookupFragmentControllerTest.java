/**
 * This Source Code Form is subject to the terms of the Mozilla Public License,
 * v. 2.0. If a copy of the MPL was not distributed with this file, You can
 * obtain one at http://mozilla.org/MPL/2.0/. OpenMRS is also distributed under
 * the terms of the Healthcare Disclaimer located at http://openmrs.org/license.
 *
 * Copyright (C) OpenMRS Inc. OpenMRS is a registered trademark and the OpenMRS
 * graphic logo is a trademark of OpenMRS Inc.
 */
package org.openmrs.module.icdhelper;

import java.util.ArrayList;
import java.util.List;

import org.junit.Assert;
import org.junit.Before;
import org.junit.Test;
import org.mockito.Mock;
import org.mockito.MockitoAnnotations;
import org.openmrs.Concept;
import org.openmrs.ConceptName;
import org.openmrs.module.ModuleException;
import org.openmrs.module.icdhelper.api.ICDHelperService;
import org.openmrs.module.icdhelper.api.ICDSearchResult;
import org.openmrs.module.icdhelper.fragment.controller.CodeLookupFragmentController;
import org.openmrs.ui.framework.SimpleObject;

import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.mockito.Matchers.anyString;

public class CodeLookupFragmentControllerTest {
	
	@Mock
	ICDHelperService service;
	
	CodeLookupFragmentController controller;
	
	@Before
	public void setup() {
		MockitoAnnotations.initMocks(this);
		controller = new CodeLookupFragmentController();
		controller.setICDHelperService(service);
	}
	
	@Test
	public void lookup_shouldReturnConceptAndMappingOfTheTypedCode() {
		Concept concept = mock(Concept.class);
		when(concept.getUuid()).thenReturn("concept-uuid-1");
		when(concept.getName()).thenReturn(new ConceptName("Cardiac arrhythmia", java.util.Locale.ENGLISH));
		ICDSearchResult result = new ICDSearchResult(concept, "BROADER-THAN", "I47.20");
		result.setDescription("Ventricular tachycardia, unspecified");
		when(service.lookupICD10Code("i4720")).thenReturn(result);
		
		SimpleObject response = controller.lookup("i4720");
		
		Assert.assertEquals(true, response.get("found"));
		Assert.assertEquals("I47.20", response.get("icdCode"));
		Assert.assertEquals("Ventricular tachycardia, unspecified", response.get("description"));
		Assert.assertEquals("BROADER-THAN", response.get("mappingType"));
		Assert.assertEquals("concept-uuid-1", response.get("conceptUuid"));
		Assert.assertEquals("Cardiac arrhythmia", response.get("conceptName"));
	}
	
	@Test
	public void lookup_shouldReturnNullConceptWhenCodeHasNoMapping() {
		ICDSearchResult result = new ICDSearchResult(null, "NO MAPPING", "Z99.9");
		result.setDescription("Dependence on unspecified enabling machines");
		when(service.lookupICD10Code("Z99.9")).thenReturn(result);
		
		SimpleObject response = controller.lookup("Z99.9");
		
		Assert.assertEquals(true, response.get("found"));
		Assert.assertEquals("NO MAPPING", response.get("mappingType"));
		Assert.assertNull(response.get("conceptUuid"));
	}
	
	@Test
	public void lookup_shouldReportInvalidCode() {
		when(service.lookupICD10Code("zzz")).thenReturn(null);
		
		SimpleObject response = controller.lookup("zzz");
		
		Assert.assertEquals(false, response.get("found"));
		Assert.assertTrue(((String) response.get("error")).contains("not a valid ICD-10-CM code"));
	}
	
	@Test
	public void lookup_shouldNotCallServiceForBlankCode() {
		SimpleObject response = controller.lookup("   ");
		
		Assert.assertEquals(false, response.get("found"));
		verify(service, never()).lookupICD10Code(anyString());
	}
	
	@Test
	public void lookup_shouldReportWhenCodeListIsNotLoaded() {
		when(service.lookupICD10Code("A00.9")).thenThrow(new IllegalStateException("not loaded"));
		
		SimpleObject response = controller.lookup("A00.9");
		
		Assert.assertEquals(false, response.get("found"));
	}
	
	@Test
	public void predictSelection_shouldReturnTheBestTenSuggestionsInRankingOrder() {
		List<ICDSearchResult> predictions = new ArrayList<ICDSearchResult>();
		for (int i = 0; i < 20; i++) {
			ICDSearchResult r = new ICDSearchResult(null, "NO MAPPING", "A00." + i);
			r.setDescription("Description " + i);
			predictions.add(r);
		}
		when(service.getPredictionsFromNote("history of ventricular tachycardia", "selection")).thenReturn(predictions);
		
		SimpleObject response = controller.predictSelection("  history of ventricular tachycardia ");
		
		Assert.assertNull(response.get("error"));
		List<?> results = (List<?>) response.get("results");
		Assert.assertEquals(10, results.size());
		Assert.assertEquals("A00.0", ((SimpleObject) results.get(0)).get("icdCode"));
		Assert.assertEquals("A00.9", ((SimpleObject) results.get(9)).get("icdCode"));
		Assert.assertEquals(false, response.get("longSelection"));
	}
	
	@Test
	public void predictSelection_shouldFlagLongSelections() {
		StringBuilder sb = new StringBuilder();
		for (int i = 0; i < 1100; i++) {
			sb.append('a');
		}
		String longText = sb.toString();
		when(service.getPredictionsFromNote(longText, "selection")).thenReturn(new ArrayList<ICDSearchResult>());
		
		SimpleObject response = controller.predictSelection(longText);
		
		Assert.assertEquals(true, response.get("longSelection"));
		Assert.assertEquals(0, ((List<?>) response.get("results")).size());
	}
	
	@Test
	public void predictSelection_shouldRejectTooShortSelectionWithoutCallingService() {
		SimpleObject response = controller.predictSelection(" a ");
		
		Assert.assertNotNull(response.get("error"));
		verify(service, never()).getPredictionsFromNote(anyString(), anyString());
	}
	
	@Test
	public void predictSelection_shouldReportModelFailures() {
		when(service.getPredictionsFromNote("some text", "selection")).thenThrow(new ModuleException("boom"));
		
		SimpleObject response = controller.predictSelection("some text");
		
		Assert.assertNotNull(response.get("error"));
		Assert.assertNull(response.get("results"));
	}
	
	@Test
	public void predictSelection_shouldReportWhenModelsAreNotReady() {
		when(service.getPredictionsFromNote("some text", "selection")).thenThrow(new IllegalStateException("loading"));
		
		SimpleObject response = controller.predictSelection("some text");
		
		Assert.assertTrue(((String) response.get("error")).contains("not ready"));
	}
}
