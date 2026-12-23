import {Page, Locator, APIRequestContext} from '@playwright/test';

const BASE_URL = process.env.E2E_BASE_URL ?? 'http://localhost:8080/openmrs';
const AUTH = 'Basic ' + Buffer.from('admin:Admin123').toString('base64');
const HEADERS = {
    'Authorization': AUTH,
    'Content-Type': 'application/json'
};

export class ICDHelperPage {
    readonly page: Page;
    readonly clinicalNoteDisplay: Locator;
    readonly predictFullButton: Locator;
    readonly predictSelectionButton: Locator;
    readonly saveButton: Locator;
    readonly errorMessage: Locator;
    readonly successMessage: Locator;
    readonly resultTable: Locator;
    readonly resultRows: Locator;
    readonly selectionTable: Locator;
    readonly selectedSummary: Locator;
    readonly selectedChips: Locator;
    readonly selectionRows: Locator;
    readonly visitNoteSelect: Locator;
    readonly extraCodeInput: Locator;
    readonly addCodeButton: Locator;
    readonly addCodeMessage: Locator;

    constructor(page: Page) {
        this.page = page;
        this.clinicalNoteDisplay = page.locator('#clinicalNoteDisplay');
        this.predictFullButton = page.getByRole('button', { name: 'Analyze full note' });
        this.predictSelectionButton = page.getByRole('button', { name: 'Predict for selection' });
        this.saveButton = page.getByRole('button', { name: 'Save selected suggestions' });
        this.errorMessage = page.locator('.error');
        this.successMessage = page.locator('#success-alert');
        this.resultTable = page.locator('#results-table');
        this.resultRows = this.resultTable.locator('tbody tr.result-row');
        this.selectionTable = page.locator('#selection-table');
        this.selectedSummary = page.locator('#selected-summary');
        this.selectedChips = page.locator('#selected-chips .sel-chip');
        this.selectionRows = this.selectionTable.locator('tbody tr.result-row');
        this.visitNoteSelect = page.locator('[name="selectedNoteUuid"]');
        this.extraCodeInput = page.locator('#extraCode');
        this.addCodeButton = page.getByRole('button', { name: 'Add code' });
        this.addCodeMessage = page.locator('#addCodeMessage');
    }

    async navigate(patientId: string, visitId: string) {
        await this.page.goto(
            `icdhelper/icdhelper.page?patientId=${patientId}&visitId=${visitId}`
        );
    }

    async selectNote(noteUuid: string) {
        await this.page.locator(`[data-note-uuid="${noteUuid}"]`).click();
    }

    async predictFull(noteUuid: string) {
        await this.selectNote(noteUuid);
        await this.predictFullButton.click();
        await this.resultTable.waitFor({ timeout: 30_000 });
    }

    async selectTextInNote(textToSelect: string) {
        await this.page.evaluate((text) => {
            const element = document.querySelector('#clinicalNoteDisplay');
            if (!element?.firstChild) return;

            const content = element.firstChild.textContent ?? '';
            const start = content.indexOf(text);
            if (start === -1) return;

            const range = document.createRange();
            range.setStart(element.firstChild, start);
            range.setEnd(element.firstChild, start + text.length);

            const sel = window.getSelection();
            sel?.removeAllRanges();
            sel?.addRange(range);
        }, textToSelect);
    }

    async predictSelection(noteUuid: string, textToSelect: string) {
        await this.selectNote(noteUuid);
        await this.selectTextInNote(textToSelect);
        await this.predictSelectionButton.click();
        // The selection suggestions are fetched without reloading the page, in their own table
        await this.selectionTable.waitFor({ state: 'visible', timeout: 30_000 });
        await this.selectionRows.first().waitFor({ timeout: 30_000 });
    }

    async selectResultByMappingType(mappingType: '<' | '>' | '=' | 'none', rows: Locator = this.resultRows) {
        let row;

        if (mappingType === 'none') {
            row = rows.filter({
                hasNot: this.page.locator('span.match-badge')
            }).first();
        } else {
            row = rows.filter({
                has: this.page.locator('span.match-badge', { hasText: mappingType })
            }).first();
        }

        await row.locator('td').first().click();
        return row;
    }

    async addAnotherCode(code: string) {
        await this.extraCodeInput.fill(code);
        await this.addCodeButton.click();
    }

    async save() {
        await this.saveButton.click({ force: true });
        await this.successMessage.waitFor({ timeout: 10_000 });
    }

    async getResultCount(): Promise<number> {
        return await this.resultRows.count();
    }

    async getResultConcepts(): Promise<string[]> {
        return await this.resultRows.locator('td:nth-child(3)').allTextContents();
    }

    async getSelectionConcepts(): Promise<string[]> {
        return await this.selectionRows.locator('td:nth-child(3)').allTextContents();
    }

    async getObsCountForPatient(request: APIRequestContext, patientUuid: string,
        conceptUuid: string): Promise<number> {
        const response = await request.get(
            `${BASE_URL}/ws/rest/v1/obs?patient=${patientUuid}&concept=${conceptUuid}&v=default`,
            { headers: HEADERS }
        );
        const data = await response.json();
        return data.results.length;
    }
}