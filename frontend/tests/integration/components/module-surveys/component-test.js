import sinon from "sinon";
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click, settled } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupWindowMock } from 'ember-window-mock';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { SURVEY_SERV__TEST_ORGIN, SURVEY_SERV_MFE_EVENTS } from 'freshservice/constants/survey-serv';
import Response from "ember-cli-mirage/response";

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TriggerPage from 'freshservice/tests/pages/components/module-surveys/triggers';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { HR_WS_TICKET_FORM_FIELDS } from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';

module('Integration | Component | module-surveys', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupWindowMock(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		window.WorkspaceStrategiesUtils = {
			getClientIdFromStrategy: function () {
				return 1;
			},
			getsearchVisiblityStrategy: function () {
				return 2;
			},
			isSharedCatalog: function () {
				return false;
			}
		};

		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');

		this.server.loadFixtures('agentsGroups');
		await this.store.findAll('workspace');

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		this.surveyServService = this.owner.lookup('service:survey-serv');
	});

	hooks.afterEach(function () {
		delete window.WorkspaceStrategiesUtils;
	});

	const MOCK_DATA = {
		'name': 'test',
		'description': 'test description',
		'surveyName': 'survey',
		'conditionText': 'Test survey'
	}

	const TEST_ACCOUNT = {
		isSingleWsMode: false,
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 8,
		csatSurvey: {
			iframe_origin: SURVEY_SERV__TEST_ORGIN
		},
		subscription: {
			subscription_plan: "Enterprise"
		}
	};

	const GLOBAL_WS_TEST_ACCOUNT = {
		isSingleWsMode: false,
		isMultiWorkspaceMode: true,
		currentWorkspaceId: 1,
		csatSurvey: {
			iframe_origin: SURVEY_SERV__TEST_ORGIN
		},
		subscription: {
			subscription_plan: "Core"
		},
		msp: true,
		mode: 'msp'
	};

	const TEST_USER = {
		privileges: ['view_triggers', 'create_triggers', 'edit_triggers', 'delete_triggers'],
		userData: {
			privileged_workspaces: { view_triggers: [8], create_triggers: [8], edit_triggers: [8], delete_triggers: [8] }
		}
	};

	async function renderComponent() {
		await render(hbs`<Admin::ModuleSurveys />`);
	}

	test('Should able to create new trigger in survey page', async function (assert) {
		this.server.get('/api/_/ws/:id/ticket_form_fields', () => {
			let fields = [...HR_WS_TICKET_FORM_FIELDS, {
				"id": 76,
				"label": "cust_single_lookup_users",
				"description": "",
				"field_type": "custom_lookup",
				"created_at": "2024-07-26T18:36:54+12:00",
				"updated_at": "2024-10-05T02:42:42+12:00",
				"position": 37,
				"required_for_closure": false,
				"workspace_id": 2,
				"name": "lf_cust_sec_lookup_users",
				"default_field": false,
				"required_for_agents": false,
				"customers_can_edit": true,
				"label_for_customers": "cust_sec_lookup_",
				"required_for_customers": false,
				"displayed_to_customers": true,
				"belongs_to_section": false,
				"choices": [],
				"nested_fields": [],
				"sections": [],
				"export_label": "cust_single_lookup_users",
				"content": null,
				"displayed_to_agents": true,
				"lookup_config": {
					"data_source": 5,
					"bo_id": null,
					"condition_fields": [],
					"link": "/lookup_choices?field_name=lf_cust_sec_lookup_users_6957494&module=ticket"
				},
				"deleted": false
			}];

			return {
				meta: {
					visible_type_field: 'true'
				},
				ticket_fields: fields
			}
		});

		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		const successFlash = spyFlashMessage('success');
		const autocompleteResponse = [
            { "id": 11, "name": "Client A" },
            { "id": 12, "name": "Client B" }
        ];
        this.server.get('/search/autocomplete/workspaces', () => {
            return { results: autocompleteResponse }
        });	

		stubCurrentAccount(GLOBAL_WS_TEST_ACCOUNT);
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.createList('survey', 10);
		await renderComponent();

		assert.ok(TriggerPage.triggerTabIsVisible, 'Trigger tab is visible');
		await TriggerPage.clickTriggerTab();
		assert.ok(TriggerPage.accordianTriggerPaneIsVisible, 'Trigger tab is visible');
		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput(MOCK_DATA.name);
		await TriggerPage.fillDescriptionInput(MOCK_DATA.description);

		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.fillSurveySearchInput('t');
		await TriggerPage.fillSurveySearchInput(MOCK_DATA.surveyName);

		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();

		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));

		await FormFields.selectBasicDropdownByClassName('all-or-any-dropdown .ember-basic-dropdown-trigger', 't:fs.common.module_views.advanced_view_query.match_all:()');

		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('Subject');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();
		await TriggerPage.fillConditionText(MOCK_DATA.conditionText);

		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('t:fs.common.workspace:()');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();
		await FormFields.autocompleteSelectMultipleByText('fieldVal', 'client', 'Client A');
		assert.dom('.autocomplete-field.select-entityType .survey-autocomplete-selected').exists({ count: 1 }, 'in msp workspace field converted to autocomplete successfully');

		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();
		await TriggerPage.channelListCardsCollection.objectAt(0).tabClick();
		await TriggerPage.clickSaveButton();

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						type: 'Email'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		assert.ok(successFlash.calledOnce, 'Trigger Created Successfully');
	});
	test('edit trigger with client configuration in condition', async function (assert) {
		const autocompleteResponse = [
            { "id": 11, "name": "Client A" },
            { "id": 12, "name": "Client B" }
        ];
        this.server.get('/search/autocomplete/workspaces', () => {
            return { results: autocompleteResponse }
        });	
		stubCurrentAccount(GLOBAL_WS_TEST_ACCOUNT);
		this.server.createList('survey-trigger', 1, { workspace_id: "1", trigger_type: 1 }, 'withQuickAssign', 'withClientConfiguration');

		await renderComponent();
		await TriggerPage.clickTriggerTab();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		assert.equal(TriggerPage.triggerTypeCount, 1, 'only one trigger type is visible');

		await TriggerPage.clickBasicsNextButton();
		assert.equal(document.querySelector('.autocomplete-field.select-entityType').innerText, 'America', 'Selected client is visible');

		await TriggerPage.clickMultiselectInput();
		await FormFields.autocompleteSelectMultipleByText('fieldVal', 'client', 'Client A');
		assert.equal(TriggerPage.autocompleteSelectedOptionCount, 2, 'new client Client A selected');

		await TriggerPage.clickConfigNextButton();

	});
	test('department autocomplete in msp', async function (assert) {
		const autocompleteResponse = [
            { "id": 11, "value": "HR" },
            { "id": 12, "value": "IT" }
        ];
        this.server.get('/search/autocomplete/departments', () => {
            return { results: autocompleteResponse }
        });	
		stubCurrentAccount(GLOBAL_WS_TEST_ACCOUNT);
		this.server.createList('survey-trigger', 1, { workspace_id: "1", trigger_type: 1 }, 'withQuickAssign', 'withEventData');

		await renderComponent();
		await TriggerPage.clickTriggerTab();
		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		assert.equal(TriggerPage.triggerTypeCount, 1, 'only one trigger type is visible');
		
		await TriggerPage.clickBasicsNextButton();

		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('Department');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();
		await FormFields.autocompleteSelectMultipleByText('fieldVal', 'HR', 'HR');
		assert.dom('.autocomplete-field.select-entityType .survey-autocomplete-selected').hasText('HR', 'selected value is displayed correctly');

		await TriggerPage.clickConfigNextButton();

	});
	test('Should throw error message when the survey list API call fails', async function (assert) {
		this.server.get('/api/_/ws/:ws_id/satisfaction-surveys', {}, 500);
		this.server.get('/api/_/ws/:ws_id/satisfaction-surveys/search', {}, 500);

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent();

		await TriggerPage.clickTriggerTab();
		assert.ok(TriggerPage.accordianTriggerPaneIsVisible, 'Trigger pane is visible');

		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput(MOCK_DATA.name);
		await TriggerPage.fillDescriptionInput(MOCK_DATA.description);
		await TriggerPage.clickAssociateSurveyLink();

		assert.ok(dangerFlash.calledOnce, 'Danger flash message shown when list API fails');

		await TriggerPage.fillSurveySearchInput(MOCK_DATA.surveyName);
		assert.ok(dangerFlash.calledTwice, 'Danger flash message shown when search API fails');
	});

	test('Should throw error message when the survey show API call fails', async function (assert) {
		this.server.get('api/_/ws/:ws_id/satisfaction-surveys/:id', {}, 500);

		this.server.createList('survey', 10);
		const dangerFlash = spyFlashMessage('danger');
		await renderComponent();

		await TriggerPage.clickTriggerTab();
		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(0).click();

		assert.ok(dangerFlash.called, 'Danger flash message shown when show API fails');
	});

	test('Should throw error message when the survey show API call fails on trigger edit modal', async function (assert) {
		this.server.get('api/_/ws/:ws_id/satisfaction-surveys/:id', {}, 400);
		this.server.createList('survey-trigger', 1, { workspace_id: "1", trigger_type: 1 }, 'withQuickAssign', 'withAdditionalData');
		const dangerFlash = spyFlashMessage('danger');
		await renderComponent();
		await TriggerPage.clickTriggerTab();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		assert.ok(dangerFlash.called, 'Danger flash message shown when show API fails');
	});

	test('Should able to dissociate new survey in trigger form', async function (assert) {
		this.server.createList('survey', 10);
		await renderComponent();

		await TriggerPage.clickTriggerTab();
		assert.ok(TriggerPage.accordianTriggerPaneIsVisible, 'Trigger pane is visible');

		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput(MOCK_DATA.name);
		await TriggerPage.fillDescriptionInput(MOCK_DATA.description);

		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.fillSurveySearchInput(MOCK_DATA.surveyName);
		await TriggerPage.clickPreviewBtn();
		await TriggerPage.clickAddSurveyBtn();
		assert.ok(TriggerPage.surveyCardVisible, 'Survey is associated');

		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));

		await TriggerPage.clickConfigBackButton();

		await TriggerPage.clickDeleteSurveyBtn();
		assert.notOk(TriggerPage.surveyCardVisible, 'Survey is dissociated');
	});

	test('Should throw error message when the create API call fails', async function (assert) {
		this.server.post('/api/_/ws/:ws_id/survey-triggers', {}, 500);

		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		const dangerFlash = spyFlashMessage('danger');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.createList('survey', 10);
		await renderComponent();

		assert.ok(TriggerPage.triggerTabIsVisible, 'Trigger tab is visible');
		await TriggerPage.clickTriggerTab();

		assert.ok(TriggerPage.accordianTriggerPaneIsVisible, 'Trigger pane is visible');

		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput(MOCK_DATA.name);
		await TriggerPage.fillDescriptionInput(MOCK_DATA.description);

		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.fillSurveySearchInput('t');
		await TriggerPage.fillSurveySearchInput(MOCK_DATA.surveyName);

		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();

		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));

		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();
		await TriggerPage.channelListCardsCollection.objectAt(0).tabClick();
		await TriggerPage.clickSaveButton();

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						type: 'Email'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();

		assert.ok(dangerFlash.calledOnce, 'Danger flash message shown when create trigger API fails');
	});

	test('Should able to vist next & previous page of new trigger modal & show unsaved dialog if the form is dirty', async function (assert) {
		this.server.createList('survey', 10);
		await renderComponent();

		assert.ok(TriggerPage.triggerTabIsVisible, 'Trigger tab is visible');
		await TriggerPage.clickTriggerTab();

		assert.ok(TriggerPage.accordianTriggerPaneIsVisible, 'Trigger pane is visible');

		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.clickCloseSideModal();

		assert.notOk(TriggerPage.isSideModalVisible, 'Side Modal is closed since we dont have any dirty changes')

		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput(MOCK_DATA.name);
		await TriggerPage.fillDescriptionInput(MOCK_DATA.description);
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.fillSurveySearchInput(MOCK_DATA.surveyName);
		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();
		await TriggerPage.clickBasicsNextButton();

		await TriggerPage.clickCloseSideModal();
		assert.ok(TriggerPage.isUnsavedDialogVisible, 'Unsaved Dialog shown')
		await TriggerPage.clickUsavedCancelBtn();

		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('Subject');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();

		await TriggerPage.clickConfigBackButton();
		await TriggerPage.clickCloseSideModal();
		await TriggerPage.clickUnsavedDialogProceedBtn();
		assert.notOk(TriggerPage.isSideModalVisible, 'Side Modal is closed')
	});

	test('Should able to open trigger side modal via button in nav bar', async function (assert) {
		this.server.create('survey-trigger', 1, { workspace_id: "8", name: 'triggerTest1', trigger_type: 1 }, 'withQuickAssign');

		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.createList('survey', 5);
		await renderComponent();

		assert.ok(TriggerPage.triggerTabIsVisible, 'Trigger tab is visible');
		await TriggerPage.clickTriggerTab();

		await TriggerPage.clickNavTriggerBtn();
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(0).click();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.onload,
				detail: {
					component: 'preview'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		await settled();
		document.querySelector.restore();

		await TriggerPage.clickCloseSideModal();
		assert.notOk(TriggerPage.isSideModalVisible, 'Side Modal is closed');
	});

	test('Should able to create new scheduled trigger in survey page', async function (assert) {
		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		const successFlash = spyFlashMessage('success');

		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.createList('survey', 10);

		await renderComponent();
		await TriggerPage.clickTriggerTab();

		assert.ok(TriggerPage.accordianTriggerPaneIsVisible, 'Trigger pane is visible');

		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput(MOCK_DATA.name);
		await TriggerPage.fillDescriptionInput(MOCK_DATA.description);
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(0).click();
		await TriggerPage.clickTriggerTypeRadioBtn.objectAt(1).click();

		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.fillSurveySearchInput('t');
		await TriggerPage.fillSurveySearchInput(MOCK_DATA.surveyName);
		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();

		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectSingle('event', '0');
		let eventField = await FormFields.getDataForField('event', true);
		assert.ok(eventField.selected, 't:fs.surveys.begin_of_month:()');

		await FormFields.selectSingle('event', '1');
		eventField = await FormFields.getDataForField('event', true);
		assert.ok(eventField.selected, 't:fs.surveys.begin_of_quarter:()');

		await FormFields.selectSingle('event', '2');
		eventField = await FormFields.getDataForField('event', true);
		assert.ok(eventField.selected, 't:fs.surveys.begin_of_year:()');

		await FormFields.selectSingle('event', '3');
		eventField = await FormFields.getDataForField('event', true);
		assert.ok(eventField.selected, 't:fs.surveys.custom:()');

		assert.ok(TriggerPage.repeatConfigVisble);

		await FormFields.selectSingle('frequency', '1');
		let frequncyField = await FormFields.getDataForField('frequency', true);
		assert.ok(frequncyField.selected, 't:fs.common.weeks:()');
		assert.ok(TriggerPage.weekDayListVisible, 'Week day list visible');

		await TriggerPage.clickWeekDayBtn.objectAt(0).click();
		await TriggerPage.clickWeekDayBtn.objectAt(1).click();

		await FormFields.selectSingle('frequency', '2');
		frequncyField = await FormFields.getDataForField('frequency', true);
		assert.ok(frequncyField.selected, 't:fs.common.months:()');

		await TriggerPage.fillIntervalInput(3);

		await FormFields.selectSingle('scheduleEnds', '1');
		let endDate = await FormFields.getDataForField('scheduleEnds', true);
		assert.ok(endDate.selected, 't:fs.common.on:()');
		await FormFields.selectSingleByText('schedule_time', '10:00 AM');
		await TriggerPage.clickConfigNextButton();
		assert.ok(TriggerPage.endFieldValidationErrorVisible, 'Required field validation error is visible');
		
		const startDateMoment = this.moment.moment().add(1, 'days');
		await FormFields.calendarSelectAnySingleDate('start_date', startDateMoment.month(), startDateMoment.year(), startDateMoment.format("YYYY-MM-DD"));
		const endDateMoment = this.moment.moment();
		await FormFields.calendarSelectAnySingleDate('end_date', endDateMoment.month(), endDateMoment.year(), endDateMoment.format("YYYY-MM-DD"));
		assert.ok(TriggerPage.endFieldValidationErrorVisible, 'End Date is greater than start date error is visible');
		await FormFields.selectSingle('scheduleEnds', '0');
		assert.notOk(TriggerPage.endFieldValidationErrorVisible);

		await FormFields.selectSingle('scheduleEnds', '2');
		endDate = await FormFields.getDataForField('scheduleEnds', true);
		assert.ok(endDate.selected, 't:fs.common.after:()');
		await TriggerPage.clickConfigNextButton();
		assert.ok(TriggerPage.endFieldValidationErrorVisible, 'Required field validation error is visible');

		await TriggerPage.fillOccurenceInput(3);
		assert.notOk(TriggerPage.endFieldValidationErrorVisible);

		await TriggerPage.fillOccurenceInput(0);
		await TriggerPage.clickConfigNextButton();
		assert.ok(TriggerPage.endFieldValidationErrorVisible, 'Value is greater than 1 error is visible');
		await TriggerPage.fillOccurenceInput(3);
		assert.notOk(TriggerPage.endFieldValidationErrorVisible);

		await FormFields.selectSingle('audience', '1');
		let audience = await FormFields.getDataForField('audience', true);
		assert.ok(audience.selected, 't:fs.common.all_agents:()');

		await FormFields.selectSingle('audience', '0');
		audience = await FormFields.getDataForField('audience', true);
		assert.ok(audience.selected, 't:fs.common.all_users:()');

		await FormFields.selectSingle('audience', '2');
		audience = await FormFields.getDataForField('audience', true);
		assert.ok(audience.selected, 't:fs.common.all_requesters:()');

		await TriggerPage.clickAddCondition();
		await TriggerPage.selectOptionByText('First Name');
		await TriggerPage.clickConditionOperatorDD.objectAt(0).click();
		await TriggerPage.fillConditionText(MOCK_DATA.conditionText);
		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();

		await TriggerPage.channelListCardsCollection.objectAt(0).tabClick();
		await TriggerPage.clickSaveButton();

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						type: 'Email'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();
		assert.ok(successFlash.calledOnce, 'Scheduled Trigger Created Successfully');
	});


	test('Should throw error message when the survey placeholders API call fails', async function (assert) {
		this.server.get('api/_/ws/:ws_id/satisfaction-surveys/:id', (schema, request) => {
			let { id } = request.params;

			if (id === 'placeholders') {
				return new Response(500, {}, {});
			} else {
				let survey = schema.surveys.find(id);
				return {
					survey: survey
				}
			}
		});

		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		const dangerFlash = spyFlashMessage('danger');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.createList('survey', 1);

		await renderComponent();
		await TriggerPage.clickTriggerTab();


		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput(MOCK_DATA.name);
		await TriggerPage.fillDescriptionInput(MOCK_DATA.description);
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();
		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));
		await TriggerPage.clickConfigNextButton();

		await settled();
		sinon.stub(document, 'querySelector').returns(mockIframeElement);
		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		document.querySelector.restore();
		assert.ok(dangerFlash.calledOnce, 'Danger flash message shown when survey placeholder API fails');
	});

	test('Should able to list triggers in the accordian list view - search + filter', async function (assert) {
		this.server.createList('survey-trigger', 9, { workspace_id: "8", trigger_type: 2 }, 'withQuickAssign');
		this.server.create('survey-trigger', 1, { workspace_id: "8", name: 'triggerTest1', trigger_type: 1 }, 'withQuickAssign');

		this.server.createList('survey-trigger', 9, { workspace_id: "1", trigger_type: 2 }, 'withQuickAssign');
		this.server.create('survey-trigger', 1, { workspace_id: "1", name: 'triggerTest1', trigger_type: 1 }, 'withQuickAssign');

		await renderComponent();
		await TriggerPage.clickTriggerTab();
		assert.ok(TriggerPage.accordianTriggerPaneIsVisible, 'Trigger pane is visible');

		assert.equal(TriggerPage.triggerItemCount, 22, 'Trigger items are visible');

		await TriggerPage.fillTriggerSearchBar('triggerTest1');
		assert.equal(TriggerPage.triggerItemCount, 4, 'Searched Trigger items are visible');

		//clear the search
		await TriggerPage.fillTriggerSearchBar('');
		assert.equal(TriggerPage.triggerItemCount, 22, 'All Trigger items are visible');

		//filter event based triggers
		await TriggerPage.clickToggleFilter();
		await FormFields.selectSingle('trigger_type', 0);
		await TriggerPage.clickFilterSave();
		assert.equal(TriggerPage.triggerItemCount, 4, 'Filtered Trigger items are visible');

		//search on top of filter
		await TriggerPage.fillTriggerSearchBar('triggerTest1');
		assert.equal(TriggerPage.triggerItemCount, 4, 'Searched Trigger items are visible');

		//clear filter
		await TriggerPage.clickResetBtn();
		await TriggerPage.fillTriggerSearchBar('');
		assert.equal(TriggerPage.triggerItemCount, 22, 'All Trigger items are visible');
	});

	test('Should able to show empty states specific to accordian view & global view', async function (assert) {
		this.server.create('survey-trigger', 1, { workspace_id: "8", name: 'triggerTest1', trigger_type: 1 }, 'withQuickAssign');
		this.server.create('survey-trigger', 1, { workspace_id: "1", name: 'triggerTest2', trigger_type: 1 }, 'withQuickAssign');

		await renderComponent();
		await TriggerPage.clickTriggerTab();

		assert.equal(TriggerPage.triggerItemCount, 4, 'All Trigger items are visible');

		await TriggerPage.fillTriggerSearchBar('triggerTest1');
		assert.equal(TriggerPage.triggerItemCount, 2, 'Searched Trigger items are visible');
		assert.ok(TriggerPage.emptyStateAccordianWiseVisible, 'Empty state accordian wise is visible');
		assert.equal(TriggerPage.emptyStateMsgText, 't:fs.surveys.empty_states.no_trigger_found_globally:()');

		//clear the search & search again
		await TriggerPage.fillTriggerSearchBar('');
		await TriggerPage.fillTriggerSearchBar('triggerTest2');
		assert.equal(TriggerPage.triggerItemCount, 2, 'Searched Trigger items are visible');
		assert.ok(TriggerPage.emptyStateAccordianWiseVisible, 'Empty state accordian wise is visible');
		assert.equal(TriggerPage.emptyStateMsgText, 't:fs.surveys.empty_states.no_trigger_configured:()');

		//clear the search & search again
		await TriggerPage.fillTriggerSearchBar('');
		await TriggerPage.fillTriggerSearchBar('triggerTest3');
		assert.ok(TriggerPage.emptyStatePageVisible, 'Empty state page wise is visible');
	});

	test('Should able to reorder triggers', async function (assert) {
		const successFlash = spyFlashMessage('success');

		this.server.createList('survey-trigger', 3, { workspace_id: "8", trigger_type: 1, active: true }, 'withQuickAssign');

		await renderComponent();
		await TriggerPage.clickTriggerTab();
		await TriggerPage.clickReorderBtn();

		assert.ok(TriggerPage.reorderListTriggerIsVisble, 'Reorder page is visible');

		let firstTriggerName = TriggerPage.reorderTriggerCardList.objectAt(0).triggerName;
		await click('.trigger-item-card-details .ember-basic-dropdown-trigger');
		assert.ok('.trigger-item-card-details .ember-basic-dropdown-content', 'Reorder Dropdown is visible')

		await TriggerPage.fillReorderSearchInput('3');
		await click('.trigger-item-card-details .basic-dropdown-item');

		assert.notEqual(TriggerPage.reorderTriggerCardList.objectAt(0).triggerName, firstTriggerName, 'Trigger is reordered');
		await TriggerPage.clickReorderSaveBtn();

		assert.ok(successFlash.calledOnce, 'Trigger reorder successfully');
	});

	test('Should able to view global trigger disabled', async function (assert) {
		this.server.createList('survey-trigger', 1, { workspace_id: "1", trigger_type: 1 }, 'withQuickAssign', 'withAdditionalData');

		await renderComponent();
		await TriggerPage.clickTriggerTab();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		assert.ok(document.querySelector('#new-trigger-form-basics [data-test-field-name="name"] input').hasAttribute('disabled'));

		await TriggerPage.clickBasicsNextButton();
		assert.ok(TriggerPage.configurationDisabledVisible);

		await TriggerPage.clickConfigNextButton();
		assert.ok(TriggerPage.saveBtnDisabled);

	});

	test('Should able to show fields as empty if its deleted', async function (assert) {
		this.server.createList('survey-trigger', 1, { workspace_id: "8", trigger_type: 1 }, 'withQuickAssign', 'withStaledAdditionalData');

		await renderComponent();
		await TriggerPage.clickTriggerTab();

		await TriggerPage.triggerItems.objectAt(1).triggerNameLink();
		await TriggerPage.clickBasicsNextButton();
		await TriggerPage.clickConfigNextButton();

		assert.equal(document.querySelectorAll('.advanced-filter-conditions .error-label').length, 2);
	});

	test('Should throw error messgae when maximum triggers per survey reached', async function (assert) {
		this.server.post('/api/_/ws/:ws_id/survey-triggers', {
			errors: [{
				detail: {
					code: 'survey_trigger_limit_exceeded'
				}
			}]
		}, 500);

		let iframeWindow = {
			postMessage: sinon.stub()
		};

		let mockIframeElement = {
			contentWindow: iframeWindow
		};

		const dangerFlash = spyFlashMessage('danger');
		this.surveyServService.setupSurveyServIframeEventListeners();
		this.server.createList('survey', 10);
		await renderComponent();
		await TriggerPage.clickTriggerTab();
		await TriggerPage.clickAddTriggerButton();
		await TriggerPage.fillNameInput(MOCK_DATA.name);
		await TriggerPage.fillDescriptionInput(MOCK_DATA.description);
		await TriggerPage.clickAssociateSurveyLink();
		await TriggerPage.surveyListCard.objectAt(0).click();
		await TriggerPage.clickAddSurveyBtn();
		await TriggerPage.clickBasicsNextButton();

		await FormFields.selectBasicDropdown('key-dropdown', 't:fs.surveys.event_changed.custom_event_changed');
		await click(document.querySelector('.from--field-dropdown .ember-power-select-option'));
		await click(document.querySelector('.to--field-dropdown .ember-power-select-option'));

		await TriggerPage.clickConfigNextButton();

		sinon.stub(document, 'querySelector').returns(mockIframeElement);

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange, detail: {
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));

		document.querySelector.restore();
		await TriggerPage.channelListCardsCollection.objectAt(0).tabClick();
		await TriggerPage.clickSaveButton();

		window.dispatchEvent(new MessageEvent('message', {
			data: {
				name: SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave, detail: {
					formValues: {
						id: 'SC_01',
						type: 'Email'
					},
					component: 'email'
				}
			},
			origin: SURVEY_SERV__TEST_ORGIN
		}));
		await settled();

		assert.ok(dangerFlash.calledOnce, 'Danger flash message shown when create trigger API fails');
	});

	test('Should throw error message when the accordian trigget list API call fails', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.get('api/_/ws/:ws_id/survey-triggers', {}, 500);

		await renderComponent();
		await TriggerPage.clickTriggerTab();

		assert.ok(dangerFlash.called, 'Danger flash message shown when list API fails');
	});

	test('Should able to paginate to next page if there is more than 100 triggers', async function (assert) {
		this.server.createList('survey-trigger', 101, { workspace_id: "8" });

		await renderComponent();
		await TriggerPage.clickTriggerTab();
		assert.equal(TriggerPage.triggerItemCount, 102, 'Trigger items are visible');

		await TriggerPage.goToNextPage();
		await TriggerPage.fillTriggerSearchBar('t');
		assert.equal(TriggerPage.triggerItemCount, 102, 'Trigger items are visible');
	});

	test('Should throw error message when triggers index api fails in reorder page', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.get('api/_/ws/:ws_id/survey-triggers', {}, 500);

		await render(hbs`<Admin::ModuleSurveys::Triggers::Reorder />`);

		assert.ok(dangerFlash.calledOnce, 'Danger flash message shown when list API fails');
	});

	test('Should throw error message when triggers reorder api fails', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.patch('api/_/ws/:ws_id/survey-triggers/reorder', {}, 500);

		this.server.createList('survey-trigger', 3, { workspace_id: "8", trigger_type: 1, active: true }, 'withQuickAssign');

		await renderComponent();
		await TriggerPage.clickTriggerTab();
		await TriggerPage.clickReorderBtn();

		assert.ok(TriggerPage.reorderListTriggerIsVisble, 'Reorder page is visible');

		await click('.trigger-item-card-details .ember-basic-dropdown-trigger');
		await TriggerPage.fillReorderSearchInput('1');
		await click('.trigger-item-card-details .basic-dropdown-item');

		let triggerList = document.querySelectorAll('.trigger-item-card-details .ember-basic-dropdown-trigger');
		let lastTriggerItem = triggerList[triggerList.length - 1];
		await click(lastTriggerItem);
		await TriggerPage.fillReorderSearchInput('2');
		await click('.trigger-item-card-details .basic-dropdown-item');

		await TriggerPage.clickReorderSaveBtn();

		assert.ok(dangerFlash.calledOnce, 'Trigger reorder successfully');
	});

	test('Should show no matched found when there is no agent in trigger list view', async function (assert) {
		this.server.get('/api/_/bootstrap/agents_groups', () => ({ agents: [], groups: []}));
		await renderComponent();
		await TriggerPage.clickTriggerTab();

		await TriggerPage.clickToggleFilter();
		await click('[data-test-field-name="trigger_created_by"] .ember-power-select-trigger');

		assert.ok(document.querySelector('[data-test-field-name="trigger_created_by"] .ember-power-select-option--no-matches-message'), 'No agents found')
	});

	test('Should show me & deactivated label in the filters in trigger list view', async function (assert) {
		const TEST_USER_ME = {
			userId: 1,
			name: 'Test User',
			privileges: ['view_triggers'],
			userData: {
				privileged_workspaces: { view_triggers: [8] }
			}
		};

		stubCurrentUser(TEST_USER_ME);
		this.server.get('/api/_/bootstrap/agents_groups', () => ({
			agents: [{
				deleted: false,
				email: "sample@freshservice.com",
				group_ids: [],
				id: 1,
				name: "Support Man",
				workspace_ids: [8]
			},
			{
				deleted: true,
				email: "rachel@freshservice.com",
				group_ids: [],
				id: 4,
				name: "Rachel",
				workspace_ids: [8]
			}], groups: []
		}));
		await renderComponent();
		await TriggerPage.clickTriggerTab();

		await TriggerPage.clickToggleFilter();
		await click('[data-test-field-name="trigger_created_by"] .ember-power-select-trigger');

		assert.equal(document.querySelectorAll('[data-test-field-name="trigger_created_by"] .ember-power-select-option').length, 2);
	});

	test('Should able to show empty states specific to global settings accordian', async function (assert) {		
		stubCurrentAccount(GLOBAL_WS_TEST_ACCOUNT);
		await renderComponent();
		await TriggerPage.clickTriggerTab();

		assert.ok(TriggerPage.emptyStateAccordianWiseVisible, 'Empty state accordian wise is visible');
		assert.equal(TriggerPage.emptyStateMsgText, 't:fs.surveys.empty_states.no_trigger_found_globally:()');
	});
})

