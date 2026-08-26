import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { click, findAll, settled } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import TimeUtil from 'freshservice/utils/time-util';
import Service from '@ember/service';
import { A } from '@ember/array';

import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import summaryComponent from 'freshservice/tests/pages/components/module-tickets/summary';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { SURVEY_SERV__TEST_ORGIN } from 'freshservice/constants/survey-serv';

const TEST_USER = {
	language: "en",
	scoped_privileges: { 0: ["edit_ticket_properties", "csat_response_view"], 1: [], 2: [], 3: [] },
	privileges: ["edit_ticket_properties", "csat_response_view"]
};

const SURVEY_SERV_ENABLED_TEST_ACCOUNT = {
	temp_features: ["csat_survey_serv"],
	csatSurvey: {
		iframe_origin: SURVEY_SERV__TEST_ORGIN
	}
};

class MockFieldsService extends Service {
	ticketFormFields = A([...ticketFormFields]);

	ticketFormFieldHash = Object.freeze({
		status: {
			choices: [
				{ id: 2, value: 'Open', stop_sla_timer: false },
				{ id: 3, value: 'Pending', stop_sla_timer: true },
				{ id: 4, value: 'Resolved', stop_sla_timer: false },
				{ id: 5, value: 'Closed', stop_sla_timer: false }
			]
		}
	});

	getFormField(fieldName, module) {
		return this[`${module}FormFields`].findBy('name', fieldName);
	}
}

module('Integration | Component | module-tickets | details | summary', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('ticketFormFields');
		this.owner.register('service:moduleFields', MockFieldsService);
		this.server.loadFixtures('tickets');
	});

	hooks.after(function () {
		this.owner.destroy("service:current-user");
		this.owner.unregister('service:moduleFields');
	});

	test('Should load SLA summary for Incident', async function(assert) {
		stubCurrentUser(TEST_USER);

		const mockTicket = await this.store.findRecord('ticket', 375);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary
			@model={{this.model}}
			@isServiceRequest={{false}}
			@closedEntity={{false}}
			@editPermission = {{true}}
			@resolvedEntity={{false}}
		/>`);

		// Status Summary component
		assert.ok(summaryComponent.summaryExists);
		assert.ok(summaryComponent.statusSummaryExists);
		assert.notOk(summaryComponent.resolutionStatusSummaryExists);

		// Due fields Summary comp
		assert.ok(summaryComponent.frDueSummaryExists);
		assert.ok(summaryComponent.resolutionDueSummaryExists);
		assert.ok(summaryComponent.editDuebyBtnExists);

		// Approval Summary component
		assert.notOk(summaryComponent.approvalInfoSummaryExists);
		assert.notOk(summaryComponent.approvalStatusSummaryExists);
		assert.notOk(summaryComponent.approvalSummaryContExists);
		assert.notOk(summaryComponent.approveBtnExists);
		assert.notOk(summaryComponent.rejectBtnExists);
		assert.notOk(summaryComponent.remarkContExists);
		assert.notOk(summaryComponent.remarkCancelBtnExists);
		assert.notOk(summaryComponent.remarkSubmitBtnExists);

		// AWS notifications summary component
		assert.notOk(summaryComponent.awsInfoContExists);
		assert.notOk(summaryComponent.resumeAwsNotificationBtnExists);

		// Resolution hours summary component
		assert.notOk(summaryComponent.resolutionHoursContExists);
		assert.notOk(summaryComponent.resolutionHoursInfoExists);

		// Feedback summary component
		assert.notOk(summaryComponent.feedbackContExists);
		assert.notOk(summaryComponent.viewFeedbackBtnExists);

		assert.notOk(summaryComponent.slaPausedTimeExists, 'SLA Paused message not shown');
	});

	test('Should load SLA summary for Service request', async function(assert) {
		stubCurrentUser(TEST_USER);

		const mockTicket = await this.store.findRecord('ticket', 369);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary
			@model={{this.model}}
			@isServiceRequest={{true}}
			@closedEntity={{false}}
			@editPermission = {{true}}
			@resolvedEntity={{false}}
		/>`);

		// Status Summary component
		assert.ok(summaryComponent.summaryExists);
		assert.ok(summaryComponent.statusSummaryExists);
		assert.notOk(summaryComponent.resolutionStatusSummaryExists);

		// Due fields Summary comp
		assert.ok(summaryComponent.frDueSummaryExists);
		assert.ok(summaryComponent.resolutionDueSummaryExists);
		assert.ok(summaryComponent.editDuebyBtnExists);

		// Approval Summary component
		assert.ok(summaryComponent.approvalInfoSummaryExists);
		assert.ok(summaryComponent.approvalStatusSummaryExists);
		assert.ok(summaryComponent.approvalSummaryContExists);
		assert.ok(summaryComponent.approveBtnExists);
		assert.ok(summaryComponent.rejectBtnExists);

		// Trigger approve button
		await summaryComponent.approveBtn();
		assert.ok(summaryComponent.remarkContExists);
		assert.ok(summaryComponent.remarkCancelBtnExists);
		assert.ok(summaryComponent.remarkSubmitBtnExists);

		// AWS notifications summary component
		assert.notOk(summaryComponent.awsInfoContExists);
		assert.notOk(summaryComponent.resumeAwsNotificationBtnExists);

		// Resolution hours summary component
		assert.notOk(summaryComponent.resolutionHoursContExists);
		assert.notOk(summaryComponent.resolutionHoursInfoExists);

		// Feedback summary component
		assert.notOk(summaryComponent.feedbackContExists);
		assert.notOk(summaryComponent.viewFeedbackBtnExists);

		assert.notOk(summaryComponent.slaPausedTimeExists, 'SLA Paused message not shown');
	});

	test('Should load SLA summary for Incident and edit due by not present', async function(assert) {
		stubCurrentUser(TEST_USER);

		const mockTicket = await this.store.findRecord('ticket', 376);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary @model={{this.model}} @editPermission={{true}} />`);

		// Status Summary component
		assert.ok(summaryComponent.summaryExists);
		assert.ok(summaryComponent.statusSummaryExists);
		assert.ok(summaryComponent.resolutionStatusSummaryExists);

		// Due fields Summary comp
		assert.notOk(summaryComponent.frDueSummaryExists);
		assert.notOk(summaryComponent.resolutionDueSummaryExists);
		assert.notOk(summaryComponent.changeDueByFormExists);
		assert.notOk(summaryComponent.editDuebyBtnExists);

		assert.notOk(summaryComponent.slaPausedTimeExists, 'SLA Paused message not shown');
	});

	test('Should load SLA summary for Incident and edit due by present', async function(assert) {
		stubCurrentUser(TEST_USER);

		const mockTicket = await this.store.findRecord('ticket', 375);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary @model={{this.model}} @modelType = "tickets" @editPermission={{true}} />`);

		// Status Summary component
		assert.ok(summaryComponent.summaryExists);
		assert.ok(summaryComponent.statusSummaryExists);
		assert.notOk(summaryComponent.resolutionStatusSummaryExists);

		// Due fields Summary comp
		assert.ok(summaryComponent.frDueSummaryExists);
		assert.ok(summaryComponent.resolutionDueSummaryExists);
		assert.ok(summaryComponent.changeDueByFormExists);
		assert.ok(summaryComponent.editDuebyBtnExists);

		assert.notOk(summaryComponent.slaPausedTimeExists, 'SLA Paused message not shown');

		// Trigger edit due by button
		await summaryComponent.editDuebyBtn();

		assert.ok(summaryComponent.dateMenuPickerContExists);
		assert.notOk(summaryComponent.datepickerContExists);
		assert.notOk(summaryComponent.datePickerFooterExists);
		assert.notOk(summaryComponent.datePickerCancelBtnExists);
		assert.notOk(summaryComponent.datePickerUpdateDisabledBtnExists);
		assert.notOk(summaryComponent.datePickerErrorBannerExists);
		assert.ok(summaryComponent.defaultDateMenuPickerExists);
		assert.ok(summaryComponent.customDatePickerBtnExists);

		// Trigger custom date time picker button
		await summaryComponent.customDatePickerBtn();

		assert.ok(summaryComponent.dateMenuPickerContExists);
		assert.ok(summaryComponent.dateValueInputExists);
		assert.ok(summaryComponent.datepickerContExists);
		assert.ok(summaryComponent.datePickerFooterExists);
		assert.ok(summaryComponent.datePickerCancelBtnExists);
		assert.ok(summaryComponent.datePickerUpdateDisabledBtnExists);
		assert.notOk(summaryComponent.datePickerErrorBannerExists);

		await click('.time-control .ember-power-select-trigger');
		assert.equal(findAll('.time-control .ember-power-select-trigger')[0]['attributes']['data-expanded'].value, 'true', 'Time select Dropdown renders when clicked inside it');

		await click('.time-control .ember-power-select-trigger');
		assert.equal(findAll('.time-control .ember-power-select-trigger')[0]['attributes']['data-expanded'].value, 'false', 'Time select Dropdown disappears when again clicked inside it');

		await click('.calendar-dropdown-month .ember-power-select-trigger');
		assert.equal(findAll('.calendar-dropdown-month .ember-power-select-trigger')[0]['attributes']['data-expanded'].value, 'true', 'Month select Dropdown renders when clicked inside it');

		await click('.calendar-dropdown-month .ember-power-select-trigger');
		assert.equal(findAll('.calendar-dropdown-month .ember-power-select-trigger')[0]['attributes']['data-expanded'].value, 'false', 'Month select Dropdown disappears when again clicked inside it');

		await click('.calendar-dropdown-year .ember-power-select-trigger');
		assert.equal(findAll('.calendar-dropdown-year .ember-power-select-trigger')[0]['attributes']['data-expanded'].value, 'true', 'Year select Dropdown renders when clicked inside it');

		await click('.calendar-dropdown-year .ember-power-select-trigger');
		assert.equal(findAll('.calendar-dropdown-year .ember-power-select-trigger')[0]['attributes']['data-expanded'].value, 'false', 'Year select Dropdown disappears when again clicked inside it');

		// Update logic case can be added only after api endpoint is ready andintegrate with UI component.
	});

	test('Should show SLA Paused Time for status with SLA timer stopped', async function (assert) {
		const moment = this.owner.lookup("service:moment");

		stubCurrentUser(TEST_USER);

		const mockTicket = await this.store.findRecord('ticket', 332);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary @model={{this.model}} />`);

		assert.notOk(summaryComponent.resolutionStatusSummaryExists, 'Resolution Status summary hidden');
		assert.notOk(summaryComponent.frDueSummaryExists, 'First Response Due summary hidden');
		assert.notOk(summaryComponent.resolutionDueSummaryExists, 'Resolution Due summary hidden');

		assert.ok(summaryComponent.slaPausedTimeExists, 'SLA Paused message is shown for SLA Paused status');
		assert.equal(summaryComponent.slaPausedTimeText, TimeUtil.getRelativeDateFromNow(mockTicket.stats.stopped_since, moment), 'SLA Paused relative time matches the time displayed');
	});

	test('Should able to view survey response from summary card', async function(assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(SURVEY_SERV_ENABLED_TEST_ACCOUNT);

		const mockTicket = await this.store.findRecord('ticket', 375);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary
			@model={{this.model}}
			@isServiceRequest={{false}}
			@closedEntity={{false}}
			@editPermission = {{true}}
			@resolvedEntity={{false}}
		/>`);

		// Feedback summary component
		assert.ok(summaryComponent.feedbackContExists);
		assert.ok(summaryComponent.viewFeedbackBtnExists);

		await summaryComponent.viewFeedbackBtn();
		await FormFields.selectBasicDropdownByClassName('requester-dropdown-trigger', 'Jack');
		assert.ok(summaryComponent.isSurveyResultVisible, 'Survey Result Modal visible');
	});

	test('Should throw error message when survey resp list api fails', async function(assert) {
		this.server.get('/api/_/csat_response', {}, 500);
		
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(SURVEY_SERV_ENABLED_TEST_ACCOUNT);

		const dangerFlash = spyFlashMessage('danger');
		const mockTicket = await this.store.findRecord('ticket', 375);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary
			@model={{this.model}}
			@isServiceRequest={{false}}
			@closedEntity={{false}}
			@editPermission = {{true}}
			@resolvedEntity={{false}}
		/>`);

		await summaryComponent.viewFeedbackBtn();
		assert.ok(dangerFlash.calledOnce, 'Danger flash message shown when list API fails');
	});

	test('Should throw error message when survey resp show api fails', async function(assert) {
		this.server.get('/api/_/csat_response/:id', {}, 500);
		
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(SURVEY_SERV_ENABLED_TEST_ACCOUNT);

		const dangerFlash = spyFlashMessage('danger');
		const mockTicket = await this.store.findRecord('ticket', 375);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary
			@model={{this.model}}
			@isServiceRequest={{false}}
			@closedEntity={{false}}
			@editPermission = {{true}}
			@resolvedEntity={{false}}
		/>`);

		await summaryComponent.viewFeedbackBtn();
		assert.ok(dangerFlash.calledOnce, 'Danger flash message shown when show API fails');
	});

	test('Should able to view old survey response from summary card', async function(assert) {
		this.server.get('/api/_/csat_response/:id', () => {
			return {
				"survey_result": {
					"question_data": [
						{
							"question": "Please tell us what you think of your support experience.",
							"answer": "Very Good"
						}
					],
					"updated_at": "2025-01-22T16:56:14+05:30",
					"score": {
						"acquired_score": 4,
						"total_score": 4
					},
					"response_data": {
						"97": 234,
						"98": "csdscds"
					},
					"survey": {
						"id": 1,
						"created_at": "2025-01-02T23:23:14+05:30",
						"updated_at": "2025-01-02T23:23:14+05:30",
						"name": "Default Survey (IT)",
						"active": true,
						"workspace_id": 2,
						"csat_link_text": "Take the survey",
						"widget_type": "csat_link_text",
						"migrated_survey": false,
						"primary_question_id": null,
						"survey_questions": [
							{
								"id": 97,
								"position": 1,
								"deleted": false,
								"question": "Please tell us what you think of your support experience.",
								"question_type": 1,
								"mandatory": false,
								"score": true,
								"emoticon": true,
								"survey_question_choices": [
									{
										"option": "Very Good",
										"id": 234,
										"position": 1,
										"deleted": false,
										"emoticon": 101,
										"rating": 4
									},
									{
										"option": "Good",
										"id": 235,
										"position": 2,
										"deleted": false,
										"emoticon": 102,
										"rating": 3
									}
								]
							},
							{
								"id": 98,
								"position": 2,
								"deleted": false,
								"question": "Thank you for your feedback! Let us know how we can improve your experience.",
								"question_type": 3,
								"mandatory": false,
								"score": false,
								"emoticon": false,
								"survey_question_choices": []
							}
						]
					}
				}
			}
		});

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(SURVEY_SERV_ENABLED_TEST_ACCOUNT);
		
		const mockTicket = await this.store.findRecord('ticket', 376);
		this.model = mockTicket;

		await render(hbs`<ModuleTickets::Details::Summary
			@model={{this.model}}
			@isServiceRequest={{false}}
			@closedEntity={{false}}
			@editPermission = {{true}}
			@resolvedEntity={{false}}
		/>`);

		// Feedback summary component
		assert.ok(summaryComponent.feedbackContExists);
		assert.ok(summaryComponent.viewFeedbackBtnExists);

		await summaryComponent.viewFeedbackBtn();		
		await settled();

		assert.ok(summaryComponent.isOldSurveyRespVisible, 'Old Survey Response visible');
	});
});
