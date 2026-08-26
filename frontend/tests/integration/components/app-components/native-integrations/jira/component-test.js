import { module, test} from 'qunit';
import { A } from '@ember/array';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import { singularize } from 'ember-inflector';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubNativeService } from 'freshservice/tests/lib/stub-native-service';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import {page, selectors} from 'freshservice/tests/pages/components/app-components/module-native-integrations/jira';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import { AIS_925 } from 'freshservice/mirage/constants/integrations/jira';

async function renderComponent() {
	await render(
		hbs`<AppComponents::NativeIntegrations::Jira
			@model = {{this.model}}
			@module = {{this.module}}
		/>`
	);
}

const RESOLVED_STATUS = {
	"self": "https://freshbugs.atlassian.net/rest/api/2/status/5",
	"description": "A resolution has been taken, and it is awaiting verification by reporter. From here issues are either reopened, or are closed.",
	"iconUrl": "https://freshbugs.atlassian.net/images/icons/statuses/resolved.png",
	"name": "Resolved",
	"untranslatedName": "Resolved",
	"id": "5",
	"statusCategory": {
		"self": "https://freshbugs.atlassian.net/rest/api/2/statuscategory/3",
		"id": 3,
		"key": "done",
		"colorName": "green",
		"name": "Done"
	}
};

const prepModuleProps = async (context, module, id) => {
	const modelName = singularize(module);
	const includeHash = { tickets: 'stats', problems: 'requester' };
	const model = await context.store.findRecord(modelName, id, { include: includeHash[module] });

	context.set('model', model);
	context.set('module', module);
};

const mockJiraWidgetSuccessResponse = (server, project = 'AIS') => {
	server.get('/api/_/application/:app_name/widget', (schema, request) => {
		const app_name = request.params.app_name;
		const queryParams = request.queryParams;
		const { item_id } = queryParams;

		if (app_name == 'jira') {
			let jiraData = A(schema.db.nativeIntegrations);
			let res = project == 'FS' ? jiraData[0].appWidget1 : jiraData[0].appWidget;
			res.widget_data.item_info.display_id = item_id;

			return res;
		}
	});
};

const mockJiraWidgetIssueResolvedResponse = (server) => {
	server.post('/api/_/http_request_proxy/fetch', (schema, request) => {
		let req = JSON.parse(request.requestBody);
		const requiredKeys = req.required_keys;

		if (req.request_type === 'fetch_issue' && requiredKeys.issue_id === 'AIS-925') {
			let response = Object.assign({}, AIS_925);
			let responseText = JSON.parse(response.text);
			responseText.fields.status = { ...RESOLVED_STATUS };
			response.text = JSON.stringify(responseText);
			return response;
		}
	});
};

const mockJiraFetchIssueReturnsErrorMessages = (server, issueId = 'AIS-925') => {
	server.post('/api/_/http_request_proxy/fetch', (schema, request) => {
		const req = JSON.parse(request.requestBody);
		const requiredKeys = req.required_keys;

		if (req.request_type === 'fetch_issue' && requiredKeys?.issue_id === issueId) {
			return {
				text: JSON.stringify({
					errorMessages: ['Issue does not exist or you do not have permission to see it.'],
				}),
				content_type: 'application/json',
				status: 200,
			};
		}
	});
};

const assertNoLinkedIssueAccordionContents = (assert, intl) => {
	assert.strictEqual(page.noLinkedIssueAccordionContent.text.title, intl.t('fs.integrations.jira.no_issue_linked'), 'Title is present as expected');
	assert.strictEqual(page.noLinkedIssueAccordionContent.text.description, intl.t('fs.integrations.jira.link_or_add_issue'), 'Description is present as expected');
	assert.strictEqual(page.noLinkedIssueAccordionContent.isLinkIssueBtnVisible, true, `'Link Issue' button is present, as expected`);
};

const assertLinkedIssueAccordionContents = (assert, project = 'AIS') => {
	const projectAis = {
		title: 'AIS-925',
		subject: 'Request for Mino Req : Adobe Illustrator CC',
		type: 'Task',
		status: 'Backlog',
		createdDate: 'November 07 2021',
	};
	const projectFs = {
		title: 'FS-166',
		subject: 'Router Faulty',
		type: 'Bug',
		status: 'Done',
		createdDate: 'July 02 2020'
	};
	const data = project === 'FS' ? projectFs : projectAis;
	const expected = { ...data, isUnlinkVisible: true, isDeleteFromJiraVisible: true };
	let {
		isVisible,
		text: { title, subject, type, status, createdDate },
		buttons: { isUnlinkVisible, isDeleteFromJiraVisible }
	} = page.linkedIssueAccordionContent;

	assert.strictEqual(isVisible, true, 'Linked issue content is visible in the accordion');
	assert.strictEqual(title, expected.title, `Linked issue title is 'AIS-925'`);
	assert.strictEqual(subject, expected.subject, `Linked issue subject is present`);
	assert.strictEqual(type, expected.type, `Linked issue type is 'Task'`);
	assert.strictEqual(status, expected.status, `Linked issue status is 'Backlog'`);
	assert.strictEqual(createdDate, expected.createdDate, `Linked issue created date is 'November 07 2021'`);
	assert.strictEqual(isUnlinkVisible, expected.isUnlinkVisible, `'unlink' button is present, as expected`);
	assert.strictEqual(isDeleteFromJiraVisible, expected.isDeleteFromJiraVisible, `'Delete from Jira' button is present, as expected`);
};

module('Integration | Component | app-components | native-integrations | jira', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('users');
		this.server.loadFixtures('problems');
		stubCurrentAccount();
	});
	

	// 1. Render component + default state (when no issue is linked) in the accordion
	test(`(module='tickets') Should render JIRA component in accordion and contains 'Link Issue' button on expanding it`, async function (assert) {
		assert.expect(4);
		stubNativeService(['jira']);
		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		assert.ok(page.accordionIsVisible, 'JIRA accordion is present, as expected');

		await page.toggleAccordion();
		assertNoLinkedIssueAccordionContents(assert, this.intl);
	});

	// 1.1 Render component + default state (when no issue is linked) in the accordion
	test(`(module='problems') Should render JIRA component in accordion and contains 'Link Issue' button on expanding it`, async function (assert) {
		assert.expect(4);
		stubNativeService(['jira']);

		await prepModuleProps(this, 'problems', 1);

		await renderComponent();
		assert.ok(page.accordionIsVisible, 'JIRA accordion is present, as expected');

		await page.toggleAccordion();
		assertNoLinkedIssueAccordionContents(assert, this.intl);
	});

	// 1.2 Render component + default state (when issue is linked) in the accordion
	test(`(module='tickets', 'problems', 'changes') Should render JIRA component in accordion and contains linked issue details on expanding it`, async function (assert) {
		stubNativeService(['jira']);
		assert.expect(13);
		// Mock API to respond with linked issue data
		mockJiraWidgetSuccessResponse(this.server);

		// Module = tickets
		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		assert.ok(page.accordionIsVisible, '(module=tickets) JIRA accordion is present, as expected');

		await page.toggleAccordion();
		assertLinkedIssueAccordionContents(assert);

		// Module = problems
		await prepModuleProps(this, 'problems', 1);

		await renderComponent();
		assert.ok(page.accordionIsVisible, '(module=problems) JIRA accordion is present, as expected');

		await page.toggleAccordion();
		assert.true(page.linkedIssueAccordionContent.isVisible, 'Linked issue content is visible in the accordion');

		// Module = changes
		await prepModuleProps(this, 'changes', 1);

		await renderComponent();
		assert.ok(page.accordionIsVisible, '(module=changes) JIRA accordion is present, as expected');

		await page.toggleAccordion();
		assert.true(page.linkedIssueAccordionContent.isVisible, 'Linked issue content is visible in the accordion');
	});

	// 1.3 Render component + default state (when issue linked and its in Closed/Resolved state) in the accordion
	test('Should render JIRA component in accordion and contains linked issue details in Closed/Resolved state, on expanding it', async function (assert) {
		stubNativeService(['jira']);

		// Mock API to respond with linked issue data
		mockJiraWidgetSuccessResponse(this.server);
		mockJiraWidgetIssueResolvedResponse(this.server);

		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();

		assert.true(page.linkedIssueAccordionContent.text.isTitleStruckThru, `Title has strike-through to denote the 'Resolved' state of the issue, as expected`);
		assert.strictEqual(page.linkedIssueAccordionContent.text.struckThruItems.length, 1, 'Only one field has strike-through class in the accordion');
	});

	// 1.4 Click unlink button on the accordion, when issue is linked and check reverted state
	test('Click unlink button on the accordion (success & failure case)', async function (assert) {
		stubNativeService(['jira']);
		assert.expect(7);
		mockJiraWidgetSuccessResponse(this.server);

		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();

		assert.true(page.linkedIssueAccordionContent.isVisible, 'Linked issue content is visible in the accordion, before Unlink is clicked');

		// API failure mock
		let failureToastrSpy = spyFlashMessage('danger');
		let EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
		this.server.post('/api/_/integrations/jira/unlink', () => { }, 400);

		await page.linkedIssueAccordionContent.buttons.clickUnlink();

		// Assert failure toastr
		assert.ok(failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected failure toastr is shown, on API failure');

		// API success mock
		let successToastrSpy = spyFlashMessage('success');
		EXPECTED_TOASTR_MSG = this.intl.t('fs.integrations.jira.issue_unlinked_successfully');
		this.server.post('/api/_/integrations/jira/unlink', () => ({ status: true }), 200);

		await page.linkedIssueAccordionContent.buttons.clickUnlink();

		// Assert success toastr
		assert.ok(successToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected success toastr is shown, on success');

		assert.notOk(page.linkedIssueAccordionContent.isVisible,
			'Linked issue content is no more visible in the accordion, after Unlink is clicked');
		assertNoLinkedIssueAccordionContents(assert, this.intl);
	});

	// 1.5 Click delete button on the accordion, when issue is linked and check reverted state
	test('Click delete button on the accordion (success & failure case)', async function (assert) {
		stubNativeService(['jira']);
		assert.expect(7);
		mockJiraWidgetSuccessResponse(this.server);

		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();

		assert.true(page.linkedIssueAccordionContent.isVisible, 'Linked issue content is visible in the accordion, before Delete is clicked');

		// API failure mock
		let failureToastrSpy = spyFlashMessage('danger');
		let EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
		this.server.delete('/api/_/integrations/jira/:integration_id', () => { }, 400);

		await page.linkedIssueAccordionContent.buttons.clickDelete();

		// Assert failure toastr
		assert.ok(failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected failure toastr is shown, on API failure');

		// API success mock
		let successToastrSpy = spyFlashMessage('success');
		EXPECTED_TOASTR_MSG = this.intl.t('fs.integrations.jira.issue_deleted_successfully');
		this.server.delete('/api/_/integrations/jira/:integration_id', () => ({ status: true }), 200);

		await page.linkedIssueAccordionContent.buttons.clickDelete();

		// Assert success toastr
		assert.ok(successToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected success toastr is shown, on success');

		assert.notOk(page.linkedIssueAccordionContent.isVisible,
			'Linked issue content is no more visible in the accordion, after Delete is clicked');
		assertNoLinkedIssueAccordionContents(assert, this.intl);
	});

	// 2. Side modal form elements check
	test(`Click 'Link Issue' button and check side modal form elements`, async function (assert) {
		stubNativeService(['jira']);
		assert.expect(7 + 2);

		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();
		await page.clickLinkIssue();

		// Default radio selection, default form
		assert.true(page.createNewIssueRdButtonIsVisible, `'Create issue' radio button is present`);
		assert.true(page.linkExistingIssueRdButtonIsVisible, `'Existing issue' radio button is present`);
		assert.true(page.isCreateNewIssueRdButtonChecked, `'Create issue' radio button is selected, by default`);
		assert.true(page.createForm.isVisible, 'Create jira issue form is visible, by default');
		assert.true(page.createForm.isProjectDdVisible, 'Project selection dropdown is visible in the form');
		assert.true(page.createForm.isIssueTypeDdVisible, 'Issue type selection dropdown is visible in the form');
		assert.ok(page.createForm.formFields.length > 0, ' Create issue form fields are visible in the form, as expected');

		// Switch radio, check form
		await page.clickLinkIssueRadioBtn();
		assert.true(page.linkExistingIssueForm.isVisible, `'Link existing issue' form is visible`);
		assert.true(page.linkExistingIssueForm.isIssueIdTextFieldVisible, `Issue ID text field is visible in the form`);
	});

	// side modal for the new endpoint
	test(`Click 'Link Issue' button and check side modal form elements for the new endpoint`, async function (assert) {
		stubNativeService(['jira']);
		assert.expect(7 + 2);

		await prepModuleProps(this, 'tickets', 4057);

		await renderComponent();
		await page.toggleAccordion();
		await page.clickLinkIssue();

		// Default radio selection, default form
		assert.true(page.createNewIssueRdButtonIsVisible, `'Create issue' radio button is present`);
		assert.true(page.linkExistingIssueRdButtonIsVisible, `'Existing issue' radio button is present`);
		assert.true(page.isCreateNewIssueRdButtonChecked, `'Create issue' radio button is selected, by default`);
		assert.true(page.createForm.isVisible, 'Create jira issue form is visible, by default');
		assert.true(page.createForm.isProjectDdVisible, 'Project selection dropdown is visible in the form');
		assert.true(page.createForm.isIssueTypeDdVisible, 'Issue type selection dropdown is visible in the form');
		assert.ok(page.createForm.formFields.length > 0, ' Create issue form fields are visible in the form, as expected');

		// Switch radio, check form
		await page.clickLinkIssueRadioBtn();
		assert.true(page.linkExistingIssueForm.isVisible, `'Link existing issue' form is visible`);
		assert.true(page.linkExistingIssueForm.isIssueIdTextFieldVisible, `Issue ID text field is visible in the form`);
	});

	// 3. Link existing issue
	test(`Click 'Link Issue' button and check link existing issue flow`, async function (assert) {
		stubNativeService(['jira']);
		assert.expect(8 + 3 + 3);

		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();

		assertNoLinkedIssueAccordionContents(assert, this.intl);	 // Accordion has no linked issue data

		await page.clickLinkIssue(); 															 // Open side modal
		await page.clickLinkIssueRadioBtn();  										 // Existing issue radio button

		assert.notOk(page.linkExistingIssueForm.hasError, 'No validation errors in link form on render');

		await page.clickLinkIssueSideModalFormSubmit();						// Check form validation

		assert.ok(page.linkExistingIssueForm.hasError,
			'Link form, has error when tried to click Link button without filling issue id input');
		assert.strictEqual(page.linkExistingIssueForm.errorText, this.intl.t('fs.validation.required'),
			'Field cant be blank error message is shown in the field');

		await page.linkExistingIssueForm.fillTextValue('AIS-925'); // Type 'AIS-925'AIS-925' value

		mockJiraWidgetSuccessResponse(this.server);
		await page.clickLinkIssueSideModalFormSubmit();						  // Link btn

		assertLinkedIssueAccordionContents(assert);								  // Accordion has linked issue data
	});

	// 4. Create new issue
	test(`Click 'Link Issue' button and check create new issue flow`, async function (assert) {
		assert.expect(13);
		stubNativeService(['jira']);
    assert.expect(13);
		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();

		assertNoLinkedIssueAccordionContents(assert, this.intl);	 // Accordion has no linked issue data

		await page.clickLinkIssue(); 															 // Open side modal, create new issue is present

		// Switch project to 'Freshservice Presales'
		await FormFields.selectBasicDropdown('jira-createform-project', 'Freshservice Presales');

		assert.notOk(page.createForm.errors.length > 0, 'No validation errors in create form on render');

		await page.clickLinkIssueSideModalFormSubmit(); 					// Check form validation

		assert.strictEqual(page.createForm.errors.filter((e) => e.text).length, 4, 'Create form has 4 required field validation errors, when submitted without filling them');

		// Fill fields
		await FormFields.selectBasicDropdown('jira-createform-task', 'Task');
		await FormFields.autocompleteSelectMultiple('reporter', 'admin', 'admin admin');
		await page.createForm.fillSubject('Text issue created via test case');
		await page.createForm.fillLabel('test-label');
		await page.createForm.fillDescription('Text description');
		await page.createForm.fillCustom('custom field filled via test case');
		mockJiraWidgetSuccessResponse(this.server, 'FS');					// FS = 'Freshservice Presales' project code
		// Click Link btn
		await page.clickLinkIssueSideModalFormSubmit();

		// Check the accordion contents
		assertLinkedIssueAccordionContents(assert, 'FS');
	});

	test('256 char Validation for summary text area field', async function (assert) {
		assert.expect(12);
		stubNativeService(['jira']);

		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();

		assertNoLinkedIssueAccordionContents(assert, this.intl);	 // Accordion has no linked issue data

		await page.clickLinkIssue(); 															 // Open side modal, create new issue is present

		await FormFields.selectBasicDropdown('jira-createform-project', 'Freshservice Presales');
		// Fill fields
		await FormFields.selectBasicDropdown('jira-createform-task', 'Task');
		await FormFields.autocompleteSelectMultiple('reporter', 'admin', 'admin admin');
		await page.createForm.fillSubject('The input less than 256 characters');
		await page.createForm.fillDescription('Text description');
		await page.createForm.fillLabel('test-label');
		await page.createForm.fillCustom('custom field filled via test case');

		mockJiraWidgetSuccessResponse(this.server, 'FS');					
		const inputValue = this.element.querySelector(selectors.summaryInputField).value;
		assert.ok(inputValue.length < 256, 'Input value length is less than 256');
		// Click Link btn
		await page.clickLinkIssueSideModalFormSubmit();
		assertLinkedIssueAccordionContents(assert, 'FS');
 });

 test('Validation for summary text area field for more than 256 characters', async function (assert) {
	assert.expect(5);
	stubNativeService(['jira']);

		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();

		assertNoLinkedIssueAccordionContents(assert, this.intl);	 // Accordion has no linked issue data

		await page.clickLinkIssue(); 															 // Open side modal, create new issue is present

		await FormFields.selectBasicDropdown('jira-createform-project', 'Freshservice Presales');
		// Fill fields
		await FormFields.selectBasicDropdown('jira-createform-task', 'Task');
		await FormFields.autocompleteSelectMultiple('reporter', 'admin', 'admin admin');
		await page.createForm.fillSubject('Lorem ipsum dolor sit amet, Lorem ipsum dolor sit amet consectetur adipiscing elit. Fusce vitae libero eget nisi aliquet scelerisque. Nullam id justo vitae lectus varius tempus. Nulla eget ante eget urna convallis tempus non at dui. Integer vitae eros a magna viverra vehicula');
		await page.createForm.fillDescription('Text description');
		await page.createForm.fillLabel('test-label');
		await page.createForm.fillCustom('custom field filled via test case');

		mockJiraWidgetSuccessResponse(this.server, 'FS');					
		const inputValue = this.element.querySelector(selectors.summaryInputField).value;
		assert.notOk(inputValue.length < 256, 'Input value length is more than 256');
		// Click Link btn
		await page.clickLinkIssueSideModalFormSubmit();
		assert.dom(selectors.maxLengthValidation).hasText("This field is too long (maximum is 255 characters)");
 });

 test('Validation for custom field', async function (assert) {
	assert.expect(5);
	stubNativeService(['jira']);
	const longString = 'check custom field'.repeat(32770);
		await prepModuleProps(this, 'tickets', 375);

		await renderComponent();
		await page.toggleAccordion();

		assertNoLinkedIssueAccordionContents(assert, this.intl);	 // Accordion has no linked issue data

		await page.clickLinkIssue(); 															 // Open side modal, create new issue is present

		await FormFields.selectBasicDropdown('jira-createform-project', 'Freshservice Presales');
		// Fill fields
		await FormFields.selectBasicDropdown('jira-createform-task', 'Task');
		await FormFields.autocompleteSelectMultiple('reporter', 'admin', 'admin admin');
		await page.createForm.fillSubject('text added by testcases');
		await page.createForm.fillDescription('Text description');
		await page.createForm.fillCustom('custom field filled via test case');
		await page.createForm.fillLabel(longString);

		mockJiraWidgetSuccessResponse(this.server, 'FS');					
		const inputValue = this.element.querySelector(selectors.createFormLabel).value;
		assert.notOk(inputValue.length < 32768, 'Input value length is more than 32768');
		// Click Link btn
		await page.clickLinkIssueSideModalFormSubmit();
		assert.dom(selectors.maxLengthValidationCustom).hasText("This field is too long (maximum is 32767 characters)");
 });

 test('Jira issue fetch API failure throws server error', async function(assert) {
	stubNativeService(['jira']);
	
	// Mock API to respond with linked issue data
	mockJiraWidgetSuccessResponse(this.server);

	// Module = changes
	await prepModuleProps(this, 'changes', 1);

	this.server.get('/api/_/application/jira/widget', () => { }, 400);

	await renderComponent();

	assert.ok(page.accordionIsVisible, '(module=changes) JIRA accordion is present, as expected');

	await page.toggleAccordion();

	assert.notOk(page.linkedIssueAccordionContent.isVisible, 'Linked issue content is not visible due to api failure');
 });

	test('when Jira returns errorMessages for linked issue, show missing jira state with unlink only', async function (assert) {
		stubNativeService(['jira']);
		mockJiraWidgetSuccessResponse(this.server);
		mockJiraFetchIssueReturnsErrorMessages(this.server, 'AIS-925');

		await prepModuleProps(this, 'tickets', 375);
		await renderComponent();
		await settled();
		await page.toggleAccordion();

		assert.true(page.linkedIssueAccordionContent.isVisible, 'linked-issue block is shown');
		assert.equal(page.linkedIssueAccordionContent.missingInJiraMessage, this.intl.t('fs.integrations.jira.issue_missing_in_jira'));
		assert.true(page.linkedIssueAccordionContent.buttons.isUnlinkVisible, 'unlink button is shown');
		assert.notOk(page.linkedIssueAccordionContent.buttons.isDeleteFromJiraVisible, 'delete from Jira is hidden when issue is missing in Jira');
	});

});
