<%
    ui.decorateWith("appui", "standardEmrPage")

    // ICD-10-CM chapters, as [first category, last category, title]. Ranges and titles follow the official
    // CDC tabular list (FY2027), where chapter 17 now extends to QA1.
    def chapterDefs = [
        ['A00', 'B99', 'Certain infectious and parasitic diseases'],
        ['C00', 'D49', 'Neoplasms'],
        ['D50', 'D89', 'Diseases of the blood and blood-forming organs and certain disorders involving the immune mechanism'],
        ['E00', 'E89', 'Endocrine, nutritional and metabolic diseases'],
        ['F01', 'F99', 'Mental, Behavioral and Neurodevelopmental disorders'],
        ['G00', 'G99', 'Diseases of the nervous system'],
        ['H00', 'H59', 'Diseases of the eye and adnexa'],
        ['H60', 'H95', 'Diseases of the ear and mastoid process'],
        ['I00', 'I99', 'Diseases of the circulatory system'],
        ['J00', 'J99', 'Diseases of the respiratory system'],
        ['K00', 'K95', 'Diseases of the digestive system'],
        ['L00', 'L99', 'Diseases of the skin and subcutaneous tissue'],
        ['M00', 'M99', 'Diseases of the musculoskeletal system and connective tissue'],
        ['N00', 'N99', 'Diseases of the genitourinary system'],
        ['O00', 'O9A', 'Pregnancy, childbirth and the puerperium'],
        ['P00', 'P96', 'Certain conditions originating in the perinatal period'],
        ['Q00', 'QA1', 'Congenital malformations, deformations, chromosomal abnormalities, and genetic disorders'],
        ['R00', 'R99', 'Symptoms, signs and abnormal clinical and laboratory findings, not elsewhere classified'],
        ['S00', 'T88', 'Injury, poisoning and certain other consequences of external causes'],
        ['U00', 'U85', 'Codes for special purposes'],
        ['V00', 'Y99', 'External causes of morbidity'],
        ['Z00', 'Z99', 'Factors influencing health status and contact with health services']
    ]
    def chapterOf = { String category ->
        def found = chapterDefs.find { category >= it[0] && category <= it[1] }
        return found ? found : ['', '', 'Other']
    }
%>

<style>
    .note-scroll-container { max-height: 150px; overflow-y: auto; border: 1px solid #eee; border-radius: 4px;
        margin-bottom: 15px; }
    .note-row { padding: 8px; border-bottom: 1px solid #f9f9f9; cursor: pointer; display: flex; justify-content:
        space-between; align-items: center; }
    .note-row:hover { background-color: #f0f7f6; }
    .note-row { position: relative; }
    .result-row:hover { background-color: #f0f7f6; }
    .result-row.selected-result { background-color: #e8f0fe !important; }
    .result-row input[type="checkbox"] { width: 16px; height: 16px; cursor: pointer; display: block; margin: auto; margin-top: 4px; }
    .selected-note { background-color: #e8f0fe !important; border-left: 4px solid #00463f; }
    .check-icon { display: none; color: #00463f; margin-left: 10px; }
    .selected-note .check-icon { display: inline; }
    .status-badge { font-size: 0.75em; padding: 4px 10px; border-radius: 12px; font-weight: bold; white-space: nowrap; }
    .match-badge { display: inline-block; font-size: 0.7em; font-weight: bold; padding: 2px 7px; border-radius: 10px;
        margin-left: 6px; vertical-align: middle; cursor: default; letter-spacing: 0.03em; }
    .match-badge.exact   { background: #d4edda; color: #155724; }
    .match-badge.narrower { background: #fff3cd; color: #856404; }
    .match-badge.broader  { background: #f8d7da; color: #721c24; }
    .match-badge.nomatch  { background: #e2e3e5; color: #383d41; }
    .match-badge:hover { opacity: 0.85; text-decoration: underline dotted; }
    .rank-col { width: 60px; text-align: center !important; vertical-align: middle; }
    .rank-badge { display: inline-block; min-width: 26px; height: 26px; line-height: 26px; padding: 0 4px;
        border-radius: 13px; background: #e6efee; color: #00463f; font-weight: bold; font-size: 0.9em;
        box-sizing: border-box; cursor: default; }
    .rank-badge:hover { opacity: 0.85; text-decoration: underline dotted; }
    .chapter-row td { background-color: #dfeae8; border-top: 3px solid #b5c9c6; padding: 6px 8px; color: #00463f; font-size: 1.02em; }
    .category-row td { background-color: #f2f6f5; border-top: 2px solid #d5e3e1; padding: 4px 8px 4px 22px; color: #00463f; }
    .category-count { color: #666; font-size: 0.85em; margin-left: 8px; }
    .manual-add { margin-top: 15px; padding: 10px; border: 1px dashed #b5c9c6; border-radius: 4px; background: #fafcfc; }
    .manual-add input[type="text"] { width: 140px; display: inline-block; margin: 0 6px 0 8px; }
    .manual-message { display: none; margin-top: 8px; color: #721c24; }
    .manual-badge { background: #e2e3e5; color: #383d41; }
    .selected-summary { display: none; margin-bottom: 12px; padding: 8px 10px; border: 1px solid #c3d6d3; border-radius: 4px;
        background: #f4f9f8; }
    .selected-summary .summary-label { font-weight: bold; color: #00463f; margin-right: 8px; }
    .sel-chip { display: inline-block; margin: 2px 6px 2px 0; padding: 2px 4px 2px 9px; border-radius: 12px; background: #e6efee;
        color: #00463f; font-weight: bold; font-size: 0.9em; white-space: nowrap; }
    .sel-chip .sel-chip-x { margin-left: 4px; padding: 0 5px; border-radius: 9px; cursor: pointer; color: #5b7571; text-decoration: none; }
    .sel-chip .sel-chip-x:hover { background: #00463f; color: #fff; }
    .selection-header td { background-color: #e8f0fe; border-top: 3px solid #b9c9ee; padding: 6px 8px; color: #1d3a78; }
    .selection-rank { background: #dfe8fb; color: #1d3a78; }
    .also-badge { display: inline-block; font-size: 0.7em; font-weight: bold; padding: 2px 7px; border-radius: 10px;
        margin-left: 6px; background: #dfe8fb; color: #1d3a78; vertical-align: middle; }
</style>

<script type="text/javascript">
    var jq = jQuery;

    // ICD-10-CM chapters [first category, last category, title], the same list as used to group the main results
    var chapterDefs = [<% chapterDefs.each { d -> %>
        ['${ d[0] }', '${ d[1] }', '${ ui.encodeJavaScript(d[2]) }'],<% } %>
    ];

    function chapterOf(category) {
        for (var i = 0; i < chapterDefs.length; i++) {
            if (category >= chapterDefs[i][0] && category <= chapterDefs[i][1]) { return chapterDefs[i]; }
        }
        return ['', '', 'Other'];
    }
    var breadcrumbs = [
        { icon: "icon-home", link: '/' + OPENMRS_CONTEXT_PATH + '/index.htm' },
        { label: "${ ui.encodeJavaScript(ui.format(patient)) }",
            link: '${ ui.pageLink("coreapps", "clinicianfacing/patient", [patientId: patient.uuid]) }'},
        { label: "ICD Helper" }
    ]

    function selectNote(element) {
        jq('.note-row').removeClass('selected-note'); // Deselect others
        jq(element).addClass('selected-note');        // Select current

        var text = jq(element).data('note-text');
        var uuid = jq(element).data('note-uuid');

        jq('#clinicalNoteDisplay').text(text);
        jq('#selectedNoteUuid').val(uuid);
    }

    jq(document).ready(function() {
        jq('.note-row').on('click', function() {
            selectNote(this);
        });
        jq('.match-badge').tooltip();
        jq('.rank-badge').tooltip();
    });

    function submitAnalysis(type) {
        var textArea = document.getElementById("clinicalNoteDisplay");
        var hiddenInput = document.getElementById("textToAnalyze");

        var finalSelection = "";
        var fullText = "";

        var placeholder = jq(textArea).find('.placeholder-text');
        if (placeholder.length > 0) {
            finalSelection = "";
        } else {
            fullText = textArea.innerText.trim();
            if (type === 'selection') {
                var selection = window.getSelection();
                finalSelection = selection.toString().trim();

                if (finalSelection.trim().length < 3) {
                    alert("Please highlight at least a few characters to analyze.");
                    return;
                }
            } else {
                finalSelection = fullText;
            }
        }

        if (!finalSelection) {
            alert("The note is empty. Please select a note first.");
            return;
        }

        hiddenInput.value = finalSelection;

        jq('#lockedNoteUuid').val(jq('#selectedNoteUuid').val());
        jq('#action').val('predict');
        jq('#analysisMode').val(type);
        jq('#icdForm').submit();
    }

    jq('#clinicalNoteDisplay').on('mouseup keyup', function() {
        var textArea = document.getElementById("clinicalNoteDisplay");
        var start = textArea.selectionStart;
        var finish = textArea.selectionEnd;
        var selection = textArea.value.substring(start, finish);
        var feedbackDiv = jq('#selectionFeedback');

        if (selection.trim().length > 1000) {
            jq('#feedbackText').text("Selection is too long. Using the Full Note model for better context.");
            feedbackDiv.show();
        } else {
            feedbackDiv.hide();
        }
    });

    function toggleResultSelection(rowElement) {
        var row = jq(rowElement);
        var checkbox = row.find('input[name="selectedResults"]');

        // Toggle the selected class
        row.toggleClass('selected-result');

        // Sync the hidden checkbox state
        var isChecked = row.hasClass('selected-result');
        checkbox.prop('checked', isChecked);
        updateSelectionTicked();
    }
    function handleCheckboxClick(event, checkboxElement) {
    event.stopPropagation();
    
    var checkbox = jq(checkboxElement);
    var row = checkbox.closest('.result-row');
    
    if (checkbox.is(':checked')) {
        row.addClass('selected-result');
    } else {
        row.removeClass('selected-result');
    }
    updateSelectionTicked();
}

    // "Add another code": the typed code is validated and linked to its CIEL concept by the server
    // (same resolution as the model suggestions), without re-running the models.
    var codeLookupUrl = '${ ui.encodeJavaScript(ui.actionLink("icdhelper", "codeLookup", "lookup")) }';

    function showAddCodeMessage(text) {
        jq('#addCodeMessage').text(text).show();
    }

    function addAnotherCode() {
        var code = jq.trim(jq('#extraCode').val());
        jq('#addCodeMessage').hide();
        if (!code) {
            showAddCodeMessage("Type an ICD-10-CM code.");
            return;
        }
        jq.getJSON(codeLookupUrl, { code: code, returnFormat: 'json' }).done(function(r) {
            if (!r.found) {
                showAddCodeMessage(r.error || "Code not found.");
                return;
            }
            // Already in the table (suggested or added before): just select it
            var existing = jq('#results-table tr.result-row, #selection-table tr.result-row').filter(function() {
                return jq(this).data('icd-code') === r.icdCode;
            }).first();
            if (existing.length) {
                existing.addClass('selected-result').find('input[name="selectedResults"]').prop('checked', true);
                updateSelectionTicked();
                showAddCodeMessage("Code " + r.icdCode + " is already in the list: it has been selected.");
                jq('#extraCode').val('');
                return;
            }
            appendManualRow(r);
            jq('#extraCode').val('').focus();
        }).fail(function() {
            showAddCodeMessage("Could not look up the code, please try again.");
        });
    }

    // Builds one suggestion row (checkbox, code, description, concept + mapping badge, rank cell).
    function buildResultRow(r, rankCell, checked) {
        var value = r.conceptUuid ? (r.conceptUuid + '|' + r.icdCode) : ('RAW:' + r.icdCode + ': ' + r.description);
        var row = jq('<tr class="result-row" style="cursor: pointer; border-bottom: 1px solid #eee;"></tr>');
        row.attr('data-icd-code', r.icdCode);
        row.data('icd-code', r.icdCode);
        if (checked) { row.addClass('selected-result'); }
        row.on('click', function() { toggleResultSelection(this); });

        var checkbox = jq('<input type="checkbox" name="selectedResults">').val(value).prop('checked', !!checked);
        checkbox.on('click', function(e) { handleCheckboxClick(e, this); });
        row.append(jq('<td style="text-align: center; vertical-align: middle;"></td>').append(checkbox));
        row.append(jq('<td></td>').append(jq('<strong></strong>').text(r.icdCode)));
        row.append(jq('<td></td>').text(r.description));

        var conceptCell = jq('<td></td>');
        if (r.mappingType === 'NO MAPPING' || !r.conceptUuid) {
            conceptCell.append(jq('<span style="color: #999; font-size: 0.9em;"></span>').text('Not found in dictionary'));
        } else {
            conceptCell.append(document.createTextNode(r.conceptName || ''));
            var badges = {
                'SAME-AS': ['exact', '=', 'Exact match: this concept maps directly to the ICD-10-CM code'],
                'NARROWER-THAN': ['narrower', '<', 'Narrower: this concept is more specific than the ICD-10-CM code, there may be additional clinical detail'],
                'BROADER-THAN': ['broader', '>', 'Broader: this concept is more general than the ICD-10-CM code, some clinical detail may be lost']
            };
            var b = badges[r.mappingType];
            if (b) {
                conceptCell.append(' ').append(jq('<span class="match-badge"></span>').addClass(b[0]).attr('title', b[2]).text(b[1]).tooltip());
            }
        }
        row.append(conceptCell);
        row.append(rankCell);
        return row;
    }

    function appendManualRow(r) {
        jq('#results-section').show();
        var body = jq('#main-body');
        if (jq('#manual-header').length === 0) {
            body.append(
                '<tr class="category-row" id="manual-header"><td colspan="5"><strong>Added manually</strong>'
                + '<span class="category-count">not suggested by the model</span></td></tr>');
        }
        var rankCell = jq('<td class="rank-col"></td>').append(
            jq('<span class="rank-badge manual-badge" title="Added manually: this code was not suggested by the model.">+</span>').tooltip());
        body.append(buildResultRow(r, rankCell, true).addClass('manual-row'));
        updateSelectionTicked();
    }

    // "Predict for selection": the highlighted text is analysed by SapBERT on the server and the suggestions are
    // shown in a separate block, without reloading the page, so the full-note list and the ticked codes are kept.
    var selectionUrl = '${ ui.encodeJavaScript(ui.actionLink("icdhelper", "codeLookup", "predictSelection")) }';
    var selectionBlockCounter = 0;

    function showSelectionMessage(text) {
        jq('#selectionMessage').text(text).show();
    }

    function predictSelection() {
        var textArea = document.getElementById("clinicalNoteDisplay");
        jq('#selectionMessage').hide();
        if (jq(textArea).find('.placeholder-text').length > 0) {
            alert("The note is empty. Please select a note first.");
            return;
        }
        var selection = window.getSelection();
        var text = jq.trim(selection.toString());
        if (text.length < 3 || !selection.anchorNode || !textArea.contains(selection.anchorNode)) {
            alert("Please highlight at least a few characters of the note to analyze.");
            return;
        }
        var status = jq('#selectionStatus').text('Analyzing the selection...').show();
        jq.ajax({ url: selectionUrl, type: 'POST', dataType: 'json', data: { text: text, returnFormat: 'json' } })
            .done(function(r) {
                status.hide();
                if (r.error) {
                    showSelectionMessage(r.error);
                    return;
                }
                renderSelectionBlock(text, r);
            })
            .fail(function() {
                status.hide();
                showSelectionMessage("Could not analyze the selection, please try again.");
            });
    }

    // Number of codes ticked in the selection block, shown in its header so that it stays visible when collapsed
    function updateSelectionTicked() {
        var n = jq('#selection-body input[name="selectedResults"]:checked').length;
        jq('#selection-ticked').text(n > 0 ? (n + ' selected') : '');
        updateSelectedSummary();
    }

    // Summary of every ticked code (full-note list, selection block and manual additions), shown above the Save button.
    // It only displays the ticked boxes; a chip's cross unticks the code.
    function updateSelectedSummary() {
        var summary = jq('#selected-summary');
        var chips = jq('#selected-chips').empty();
        var seen = {};
        var count = 0;
        jq('input[name="selectedResults"]:checked').each(function() {
            var box = jq(this);
            var row = box.closest('tr.result-row');
            var code = row.data('icd-code');
            if (!code || seen[code]) { return; }
            seen[code] = true;
            count++;
            var cross = jq('<a class="sel-chip-x" title="Untick this code" href="javascript:void(0)">&times;</a>').on('click', function() {
                box.prop('checked', false);
                row.removeClass('selected-result');
                updateSelectionTicked();
            });
            chips.append(jq('<span class="sel-chip"></span>').text(code).append(cross));
        });
        jq('#selected-count').text(count + ' selected:');
        summary.toggle(count > 0);
    }

    // Collapse / expand the selection suggestions with one click
    function toggleSelectionSection() {
        jq('#selection-wrap').slideToggle(120);
        jq('#selection-chevron').toggleClass('icon-chevron-down icon-chevron-right');
    }

    function showSelectionSection() {
        jq('#selection-section').show();
        jq('#selection-wrap').show();
        jq('#selection-chevron').removeClass('icon-chevron-right').addClass('icon-chevron-down');
    }

    // Removes the chapter / category / header rows that no longer have any code below them
    function pruneEmptyGroups(body) {
        body.children('tr.category-row').each(function() {
            if (!jq(this).next().hasClass('result-row')) { jq(this).remove(); }
        });
        body.children('tr.chapter-row').each(function() {
            if (!jq(this).next().hasClass('category-row')) { jq(this).remove(); }
        });
        body.children('tr.selection-header').each(function() {
            if (!jq(this).next().hasClass('chapter-row')) { jq(this).remove(); }
        });
    }

    function groupRow(cssClass, block, label, title, count) {
        var cell = jq('<td colspan="5"></td>').append(jq('<strong></strong>').text(label));
        if (title) { cell.append(' ').append(document.createTextNode(title)); }
        cell.append(jq('<span class="category-count"></span>').text(count + ' suggested code' + (count > 1 ? 's' : '')));
        return jq('<tr></tr>').addClass(cssClass).attr('data-block', block).append(cell);
    }

    function renderSelectionBlock(text, r) {
        showSelectionSection();
        jq('#shared-actions').show();
        var body = jq('#selection-body');

        // A new selection replaces the previous suggestions, except the codes that were ticked
        body.find('tr.result-row').not(':has(input:checked)').remove();
        pruneEmptyGroups(body);

        selectionBlockCounter++;
        var block = selectionBlockCounter;
        var already = [];
        var fresh = [];
        jq.each(r.results, function(i, item) {
            var existing = jq('#results-table tr.result-row, #selection-table tr.result-row').filter(function() {
                return jq(this).data('icd-code') === item.icdCode;
            }).first();
            if (existing.length) {
                // Not repeated: the existing row is flagged instead
                already.push(item.icdCode);
                if (existing.find('.also-badge').length === 0) {
                    existing.children('td').eq(1).append(
                        jq('<span class="also-badge" title="This code is also suggested for the selected text"></span>').text('also in selection'));
                }
                return;
            }
            fresh.push({ item: item, rank: i + 1 });
        });

        // Group by chapter, then by category (first 3 characters), ordered by best rank, like the main list
        var chapters = [];
        var chapterIndex = {};
        jq.each(fresh, function(k, entry) {
            var category = entry.item.icdCode.substring(0, 3);
            var info = chapterOf(category);
            var key = info[0] + info[1];
            if (!(key in chapterIndex)) {
                chapterIndex[key] = chapters.length;
                chapters.push({ info: info, count: 0, categories: [], categoryIndex: {} });
            }
            var chapter = chapters[chapterIndex[key]];
            if (!(category in chapter.categoryIndex)) {
                chapter.categoryIndex[category] = chapter.categories.length;
                chapter.categories.push({ name: category, entries: [] });
            }
            chapter.categories[chapter.categoryIndex[category]].entries.push(entry);
            chapter.count++;
        });

        var label = text.length > 70 ? (text.substring(0, 70) + '...') : text;
        var info = ' ' + r.results.length + ' suggested code' + (r.results.length > 1 ? 's' : '');
        if (already.length > 0) { info += ' - already in the list: ' + already.join(', '); }
        if (r.longSelection) { info += ' - long selection, analyzed with the full-note model'; }
        var elements = [];
        elements.push(jq('<tr class="selection-header"></tr>').attr('data-block', block).append(
            jq('<td colspan="5"></td>')
                .append(jq('<strong></strong>').text('Selected text: "' + label + '"'))
                .append(jq('<span class="category-count"></span>').text(info)))[0]);
        jq.each(chapters, function(c, chapter) {
            var range = chapter.info[0] ? (chapter.info[0] + '\u2013' + chapter.info[1]) : '';
            elements.push(groupRow('chapter-row', block, range, chapter.info[2], chapter.count)[0]);
            jq.each(chapter.categories, function(g, category) {
                elements.push(groupRow('category-row', block, category.name, '', category.entries.length)[0]);
                jq.each(category.entries, function(e, entry) {
                    var rankCell = jq('<td class="rank-col"></td>').append(
                        jq('<span class="rank-badge selection-rank" title="Rank among the suggestions for this selection (not the rank for the full note)"></span>')
                            .text(entry.rank).tooltip());
                    elements.push(buildResultRow(entry.item, rankCell, false).attr('data-block', block)[0]);
                });
            });
        });
        body.prepend(elements);
        updateSelectionTicked();
    }

    function saveSelected() {
        var selectedValues = jq("input[name='selectedResults']:checked")

        if (selectedValues.length === 0) {
            alert("Please select at least one code to save.");
            return;
        }

        jq('#action').val('save');

        // The note the diagnoses are attached to. It is normally locked when the full note is analyzed, but the
        // selection suggestions are fetched without submitting the form, so fall back on the selected note.
        if (!jq('#lockedNoteUuid').val()) {
            jq('#lockedNoteUuid').val(jq('#selectedNoteUuid').val());
        }

        // Clear any previous hidden clones to prevent duplicates if the user clicks twice
        jq('#icdForm .temp-save-input').remove();

        selectedValues.each(function() {
            var val = jq(this).val();
            jq('#icdForm').append(
                jq('<input type="hidden" name="selectedResults" class="temp-save-input">').val(val)
            );
        });
        jq('#icdForm').submit();
    }
</script>

<form id="icdForm" method="post" action="icdhelper.page?patientId=${patient.uuid}&visitId=${visit.uuid}">
    <input type="hidden" id="textToAnalyze" name="clinicalNote" value="">
    <input type="hidden" id="selectedNoteUuid" name="selectedNoteUuid" value="${selectedNoteUuid ?: ''}">
    <input type="hidden" id="analysisMode" name="analysisMode" value="full">
    <input type="hidden" id="action" name="action" value="">
    <input type="hidden" id="lockedNoteUuid" name="lockedNoteUuid" value="${lockedNoteUuid ?: ''}">

    <h2>Intelligent ICD Coding Helper (ICD-10-CM)</h2>

    <div class="info-section">
        <div class="info-header" onclick="jq('#picker-body').slideToggle()" style="cursor: pointer;">
            <h3><i class="icon-list-ul"></i> Select a visit note</h3>
        </div>
        <div id="picker-body" class="info-body">
        <% if (binding.variables.containsKey('visitNotes') && visitNotes) { %>
            <div class="note-scroll-container">
                <% visitNotes.each { note -> %>
                    <div class="note-row ${selectedNoteUuid == note.uuid ? 'selected-note' : ''}"
                         data-note-text="${ ui.escapeHtml(note.valueText).replace('"', '&quot;').replace("'", "&#39;") }"
                         data-note-uuid="${ note.uuid }">
                        <span>${ ui.format(note.obsDatetime) } - ${ ui.escapeHtml(note.valueText.take(50)) }...</span>
                    </div>
                <% } %>
            </div>
        <% } else { %>
            <p>No previous notes found for this visit.</p>
        <% } %>
        </div>
    </div>

    <label><strong>Clinical note:</strong></label>
    <div id="clinicalNoteDisplay"
        style="min-height: 150px; height: 200px; overflow-y: auto; border: 1px solid #ddd;
            padding: 10px; background-color: #f9f9f9; white-space: pre-wrap; text-align: left;
            vertical-align: top; display: block; box-sizing: border-box;"
        ><%
        if (binding.variables.containsKey('fullNote') && fullNote) {
        %>${ ui.escapeHtml(fullNote) }<%
        } else {
        %><span class="placeholder-text" style="color: #999; font-style: italic;">
            Select a visit note from the list above to begin analysis...
        </span><% } %>
    </div>

    <div id="selectionFeedback" style="display: none; padding: 10px; margin-top: 5px;
         background-color: #fff3cd; border: 1px solid #ffeeba; color: #856404; border-radius: 4px;">
        <i class="icon-info-sign"></i><span id="feedbackText"></span>
    </div>
    <div style="margin-top: 15px;">
        <button type="button" class="confirm" onclick="submitAnalysis('full')">
            Analyze full note
        </button>

        <button type="button" class="button" onclick="predictSelection()">
            Predict for selection
        </button>
        <span id="selectionStatus" style="display: none; margin-left: 10px; color: #666;"></span>
        <div id="selectionMessage" class="manual-message"></div>
    </div>
</form>

<% if (binding.variables.containsKey('successMessage') && successMessage) { %>
    <div id="success-alert" class="note-container" style="margin-top: 15px; background-color: #d4edda; color: #155724; padding: 10px; border: 1px solid #c3e6cb; border-radius: 4px; margin-bottom: 15px;">
        <i class="icon-ok"></i> ${ successMessage }
    </div>
<% } %>

<div class="info-section" id="selection-section" style="margin-top: 30px; display: none;">
    <div class="info-header" onclick="toggleSelectionSection()" style="cursor: pointer;"
         title="Click to collapse or expand">
        <h3><i class="icon-chevron-down" id="selection-chevron"></i> Suggestions for the selected text
            <span class="category-count" id="selection-ticked"></span></h3>
    </div>
    <div class="info-body" id="selection-wrap">
        <table id="selection-table">
            <thead>
                <tr>
                    <th style="width: 30px;"></th>
                    <th>ICD-10-CM Code</th>
                    <th>ICD-10-CM Description</th>
                    <th>Concept Name</th>
                    <th class="rank-col">Rank</th>
                </tr>
            </thead>
            <tbody id="selection-body"></tbody>
        </table>
    </div>
</div>

<%
    def fullResults = (binding.variables.containsKey('icdResults') && icdResults) ? icdResults : []
%>
    <div class="info-section" id="results-section" style="margin-top: 30px;${ fullResults ? '' : ' display: none;' }">
        <div class="info-header">
            <h3>Suggested codes and concepts</h3>
        </div>

        <div class="info-body">
            <table id="results-table">
                <thead>
                    <tr>
                        <th style="width: 30px;"></th>
                        <th>ICD-10-CM Code</th>
                        <th>ICD-10-CM Description</th>
                        <th>Concept Name</th>
                        <th class="rank-col">Rank</th>
                    </tr>
                </thead>
                <tbody id="main-body">
                    <%
                        // Group the suggestions by chapter, then by category (first 3 characters, e.g. "I11").
                        // Chapters and categories are ordered by their best-ranked code, and each code keeps
                        // its global rank.
                        def chapters = new LinkedHashMap()
                        fullResults.eachWithIndex { r, i ->
                            def cat = r.icdCode ? r.icdCode.take(3) : '?'
                            def ch = chapterOf(cat)
                            def chKey = ch[0] + ch[1]
                            if (!chapters.containsKey(chKey)) {
                                chapters[chKey] = [info: ch, categories: new LinkedHashMap(), count: 0]
                            }
                            def chapter = chapters[chKey]
                            if (!chapter.categories.containsKey(cat)) { chapter.categories[cat] = [] }
                            chapter.categories[cat] << [result: r, rank: i]
                            chapter.count = chapter.count + 1
                        }
                    %>
                    <% chapters.each { chKey, chapter -> %>
                        <tr class="chapter-row">
                            <td colspan="5"><strong>${ chapter.info[0] ? (chapter.info[0] + '–' + chapter.info[1]) : '' }</strong>
                                ${ chapter.info[2] }
                                <span class="category-count">${ chapter.count } suggested code${ chapter.count > 1 ? 's' : '' }</span>
                            </td>
                        </tr>
                    <% chapter.categories.each { category, entries -> %>
                        <tr class="category-row">
                            <td colspan="5"><strong>${ category }</strong>
                                <span class="category-count">${ entries.size() } suggested code${ entries.size() > 1 ? 's' : '' }</span>
                            </td>
                        </tr>
                    <% entries.each { entry -> def result = entry.result; def rank = entry.rank %>
                        <tr class="result-row" data-icd-code="${ result.icdCode }" onclick="toggleResultSelection(this)" style="cursor: pointer; border-bottom: 1px solid #eee;">
                            <td style="text-align: center; vertical-align: middle;">
                                <input type="checkbox" name="selectedResults"
                                value="${result.concept ? (result.concept.uuid + '|' + result.icdCode ) : ('RAW:' + result.icdCode + ': ' + result.description)}"
                                onclick="handleCheckboxClick(event, this)"> 
                            </td>
                            <td><strong>${ result.icdCode }</strong></td>
                            <td>${ result.description }</td>
                            <td>
                                <% if (result.mappingType == 'NO MAPPING') { %>
                                    <span style="color: #999; font-size: 0.9em;">Not found in dictionary</span>
                                <% } else { %>
                                    ${ ui.format(result.concept) }
                                <% } %>

                                <% if (result.mappingType == 'SAME-AS') { %>
                                        <span class="match-badge exact" title="Exact match: this concept maps directly to the ICD-10-CM code">
                                            =
                                        </span>
                                    <% } else if (result.mappingType == 'NARROWER-THAN') { %>
                                        <span class="match-badge narrower" title="Narrower: this concept is more specific than the ICD-10-CM code, there may be additional clinical detail">
                                            <
                                        </span>
                                    <% } else if (result.mappingType == 'BROADER-THAN') { %>
                                        <span class="match-badge broader" title="Broader: this concept is more general than the ICD-10-CM code, some clinical detail may be lost">
                                            >
                                        </span>
                                    <% } %>
                            </td>
                            <td class="rank-col"><span class="rank-badge" title="Position in the model's ranking: 1 = most likely code. This is an order, not a probability.">${ rank + 1 }</span></td>
                        </tr>
                    <% } %>
                    <% } %>
                    <% } %>
                </tbody>
            </table>
        </div>
    </div>

    <div id="shared-actions" style="${ fullResults ? '' : 'display: none;' }">
        <div class="manual-add">
            <label for="extraCode"><strong>Missing a code?</strong> Add another ICD-10-CM code:</label>
            <input type="text" id="extraCode" maxlength="10" placeholder="e.g. I47.20" autocomplete="off"
                   onkeydown="if (event.key === 'Enter') { event.preventDefault(); addAnotherCode(); }">
            <button type="button" class="button" id="addCodeButton" onclick="addAnotherCode()">Add code</button>
            <div id="addCodeMessage" class="manual-message"></div>
        </div>
        <div style="margin-top: 20px; border-top: 1px solid #eee; padding-top: 15px;">
            <div id="selected-summary" class="selected-summary">
                <span class="summary-label" id="selected-count"></span><span id="selected-chips"></span>
            </div>
            <button type="button" class="confirm" onclick="saveSelected()">
                Save selected suggestions
            </button>
        </div>
    </div>

<% if (binding.variables.containsKey('error') && error) { %>
    <div id="error-alert" class="note-container" style="margin-top: 15px; background-color: #f8d7da; color: #721c24; padding: 10px; border: 1px solid #f5c6cb; border-radius: 4px; margin-bottom: 15px;">
        <i class="icon-remove-sign"></i> ${ error }
    </div>
<% } %>
