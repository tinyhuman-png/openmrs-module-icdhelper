import { test, expect } from '../fixtures';
import { ICDHelperPage } from '../pages/ICDHelperPage';

test.describe('ICDHelper module', () => {
    let icdPage: ICDHelperPage;

    test.beforeAll(async ({ request }) => {
        await request.post('/ws/rest/v1/systemsetting', {
            data: {
                property: 'icdhelper.modelPath',
                value: '/openmrs/icdhelper/models',
            },
            headers: {
                'Authorization': 'Basic ' + Buffer.from('admin:Admin123').toString('base64'),
                'Content-Type': 'application/json'
            },
        });
    });

    test.beforeEach(async ({ page }) => {
        icdPage = new ICDHelperPage(page);
    });

    test('should display empty state on GET', async ({ page, patient, visit }) => {
        await page.waitForTimeout(200);
        await icdPage.navigate(patient.uuid, visit.uuid);

        await expect(icdPage.resultTable).not.toBeVisible();
        await expect(icdPage.selectionTable).not.toBeVisible();
        await expect(icdPage.errorMessage).not.toBeVisible();
        await expect(icdPage.successMessage).not.toBeVisible();
    });

    test('full note predict and save workflow', async ({ page, request, patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.predictFull(visitNoteObs.uuid);

        // Structural assertions
        await expect(icdPage.resultRows).toHaveCount(20);
        const allCells = icdPage.resultRows.locator('td:not(:first-child)');
        const areAllCellsPopulated = await allCells.evaluateAll((cells) =>
            cells.every(cell => {
                const text = cell.textContent?.trim();
                return text !== undefined && text !== null && text.length > 0 && text !== 'null';
            })
        );
        expect(areAllCellsPopulated).toBeTruthy();

        // Select one SAME-AS and one NO MAPPING result
        await icdPage.selectResultByMappingType('=');
        await icdPage.selectResultByMappingType('none');
        await icdPage.save();

        await expect(icdPage.successMessage).toBeVisible();
        await expect(icdPage.successMessage).toHaveText("Diagnoses successfully saved to the patient record.")
        await expect(icdPage.errorMessage).not.toBeVisible();

        // Verify persistence via REST API
        const codedCount = await icdPage.getObsCountForPatient(
            request, patient.uuid,
            '1284AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
        );
        const nonCodedCount = await icdPage.getObsCountForPatient(
            request, patient.uuid,
            '161602AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
        );
        expect(codedCount).toBeGreaterThanOrEqual(1);
        expect(nonCodedCount).toBeGreaterThanOrEqual(1);
    });

    test('add another code links it to a CIEL concept without re-running the model', async ({ patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.predictFull(visitNoteObs.uuid);
        await expect(icdPage.resultRows).toHaveCount(20);

        // A valid code, unlikely to be suggested, typed without the dot is added, selected, and shown with its concept
        await icdPage.addAnotherCode('q909');
        await expect(icdPage.resultRows).toHaveCount(21);
        const added = icdPage.resultRows.filter({ hasText: 'Q90.9' }).last();
        await expect(added.locator('input[name="selectedResults"]')).toBeChecked();
        await expect(added.locator('.manual-badge')).toBeVisible();

        // An invalid code is rejected with a message and nothing is added
        await icdPage.addAnotherCode('XYZ');
        await expect(icdPage.addCodeMessage).toBeVisible();
        await expect(icdPage.resultRows).toHaveCount(21);
    });

    test('selection mode predict and save workflow', async ({ page, request, patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.predictSelection(visitNoteObs.uuid, 'acute symptoms');

        await expect(icdPage.selectionRows.first()).toBeVisible();

        // Structural assertions: the best 10 suggestions for the selection
        await expect(icdPage.selectionRows).toHaveCount(10);
        const allCells = icdPage.selectionRows.locator('td:not(:first-child)');
        const areAllCellsPopulated = await allCells.evaluateAll((cells) =>
            cells.every(cell => {
                const text = cell.textContent?.trim();
                return text !== undefined && text !== null && text.length > 0 && text !== 'null';
            })
        );
        expect(areAllCellsPopulated).toBeTruthy();

        // Tick the first two suggestions of the selection block. The mapping types among only the best 10
        // suggestions depend on the dictionary loaded in the environment, so none is assumed here.
        await icdPage.selectionRows.nth(0).locator('td').first().click();
        await icdPage.selectionRows.nth(1).locator('td').first().click();
        await expect(icdPage.selectedChips).toHaveCount(2);
        await icdPage.save();

        await expect(icdPage.successMessage).toBeVisible();
        await expect(icdPage.successMessage).toHaveText("Diagnoses successfully saved to the patient record.")
        await expect(icdPage.errorMessage).not.toBeVisible();

        // Verify persistence via REST API
        const codedCount = await icdPage.getObsCountForPatient(
            request, patient.uuid,
            '1284AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
        );
        const nonCodedCount = await icdPage.getObsCountForPatient(
            request, patient.uuid,
            '161602AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
        );
        // Whatever their mapping, at least one of the ticked codes was saved (coded or non-coded diagnosis)
        expect(codedCount + nonCodedCount).toBeGreaterThanOrEqual(1);
    });

    test('summary of selected codes follows the ticked boxes and its crosses untick', async ({ patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.predictFull(visitNoteObs.uuid);
        await expect(icdPage.selectedSummary).not.toBeVisible();

        // Ticking two codes of the full-note list, then adding a third one manually
        await icdPage.resultRows.nth(0).locator('td').first().click();
        await icdPage.resultRows.nth(1).locator('td').first().click();
        await icdPage.addAnotherCode('q909');
        await expect(icdPage.selectedSummary).toBeVisible();
        await expect(icdPage.selectedChips).toHaveCount(3);

        // The cross of a chip unticks the code
        await icdPage.selectedChips.first().locator('.sel-chip-x').click();
        await expect(icdPage.selectedChips).toHaveCount(2);
        await expect(icdPage.resultRows.nth(0).locator('input[name="selectedResults"]')).not.toBeChecked();
    });

    test('selection suggestions are added without removing the full-note list', async ({ patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.predictFull(visitNoteObs.uuid);
        await expect(icdPage.resultRows).toHaveCount(20);

        await icdPage.predictSelection(visitNoteObs.uuid, 'acute symptoms');

        // The full-note list is untouched, and the selection has its own block
        await expect(icdPage.resultRows).toHaveCount(20);
        await expect(icdPage.selectionTable).toBeVisible();
        expect(await icdPage.selectionRows.count()).toBeLessThanOrEqual(10);
    });

    test('saving is idempotent: no duplicate diagnoses on second save', async ({ page, request, patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.predictFull(visitNoteObs.uuid);
        await icdPage.selectResultByMappingType('=');
        await icdPage.save();

        const countAfterFirst = await icdPage.getObsCountForPatient(
            request, patient.uuid,
            '1284AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
        );

        // Run the exact same flow again
        await icdPage.predictFull(visitNoteObs.uuid);
        await icdPage.selectResultByMappingType('=');
        await icdPage.save();

        const countAfterSecond = await icdPage.getObsCountForPatient(
            request, patient.uuid,
            '1284AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA'
        );

        // Should not have created new obs
        expect(countAfterSecond).toBe(countAfterFirst);
    });

    test('note selection locks the displayed note after prediction', async ({ page, patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.selectNote(visitNoteObs.uuid);

        // Note should be displayed before prediction
        await expect(icdPage.clinicalNoteDisplay).toBeVisible();
        const noteTextBefore = await icdPage.clinicalNoteDisplay.textContent();

        await icdPage.predictFullButton.click();
        await icdPage.resultTable.waitFor({ timeout: 30_000 });

        // Note should remain displayed after prediction
        await expect(icdPage.clinicalNoteDisplay).toBeVisible();
        const noteTextAfter = await icdPage.clinicalNoteDisplay.textContent();
        expect(noteTextAfter?.trim()).toBe(noteTextBefore?.trim());
    });

    test('switching notes updates the displayed content', async ({ page, patient, visit, visitNoteObs, secondVisitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.selectNote(visitNoteObs.uuid);
        const firstNoteText = await icdPage.clinicalNoteDisplay.textContent();

        await icdPage.selectNote(secondVisitNoteObs.uuid);
        const secondNoteText = await icdPage.clinicalNoteDisplay.textContent();

        expect(firstNoteText).not.toBe(secondNoteText);
    });

    test('should show error when predicting with no note selected', async ({ page, patient, visit }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);

        page.once('dialog', async dialog => {
            expect(dialog.type()).toBe('alert');
            expect(dialog.message()).toBe('The note is empty. Please select a note first.');
            await dialog.dismiss();
        });

        await icdPage.predictFullButton.click();
        await expect(icdPage.resultTable).not.toBeVisible();
    });

    test('should show error when saving with nothing selected', async ({ page, patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);
        await icdPage.predictFull(visitNoteObs.uuid);

        page.once('dialog', async dialog => {
            expect(dialog.type()).toBe('alert');
            expect(dialog.message()).toBe('Please select at least one code to save.');
            await dialog.dismiss();
        });

        await icdPage.saveButton.click({ force: true });
        await expect(icdPage.successMessage).not.toBeVisible();
    });

    test('full note and selection mode produce different results for same note', async ({ page, patient, visit, visitNoteObs }) => {
        await icdPage.navigate(patient.uuid, visit.uuid);

        // Get full note results
        await icdPage.predictFull(visitNoteObs.uuid);
        const fullNoteCount = await icdPage.getResultCount();
        const fullNoteConcepts = await icdPage.getResultConcepts();

        // Get selection results on a substring (shown in their own block)
        await icdPage.predictSelection(visitNoteObs.uuid, 'acute symptoms');
        const selectionConcepts = await icdPage.getSelectionConcepts();

        // Results should differ
        const areDifferent =
            JSON.stringify(fullNoteConcepts) !== JSON.stringify(selectionConcepts);
        expect(areDifferent).toBeTruthy();
    });
});