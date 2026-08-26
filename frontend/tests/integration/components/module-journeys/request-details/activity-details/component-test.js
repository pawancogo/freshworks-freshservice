import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, settled } from '@ember/test-helpers';
import { run } from '@ember/runloop';
import { hbs } from 'ember-cli-htmlbars';
import { clickTrigger, typeInSearch, selectChoose } from 'ember-power-select/test-support/helpers';
import DetailsSection from 'freshservice/tests/pages/components/module-journey/activity-details/activity-details-section';
import ActivityDetails from 'freshservice/tests/pages/components/module-journey/activity-details/activity-details';
import JourneyData from 'freshservice/tests/pages/components/app-components/journey-data';
import FormEntity from 'freshservice/tests/pages/components/module-journey/activity-details/form-entity';
import { JOURNEY_ENTITY_STATUS_MAP, JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';
import REQUESTERS from 'freshservice/mirage/fixtures/requesters';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import * as commonUtils from 'freshservice/utils/common';

module('Integration | Component | module-journeys/request-details/activity-details', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');
		this.journeyRequestService = this.owner.lookup('service:journey-request');
		this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT]);
		this.server.canSkipActivity = true;
		this.server.canUpdateActivity = true;
		this.updatedActivityData = {};
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
		this.server.canSkipActivity = false;
		this.server.canUpdateActivity = false;
	});

	async function renderComponent({ _this, traits, options = {}, includeAssignee = true, showJourneyRequestSection = false, messagePort = null }) {
		const assignee = REQUESTERS[0];
		const activityJson = _this.server.create('journey-request-activity', ...traits, {
			...options,
			assignee_id: includeAssignee? assignee.id : null
		});

		const journeyRequest = _this.server.create('journey-request', {
			status: JOURNEY_ENTITY_STATUS_MAP.in_progress
		});
		_this.journeyRequest = await _this.store.findRecord('journey-request', journeyRequest.id);

		const ticket = _this.server.create('ticket');
		_this.store.pushPayload({ 'ticket': ticket });

		_this.store.pushPayload({ 'journey-request-activity': activityJson });
		_this.activity = _this.store.peekRecord('journey-request-activity', activityJson.id);

		_this.activity.data.assignee = assignee;
		_this.activity.data.display_id = ticket.id;

		_this.messagePort = messagePort;
		_this.showJourneyRequestSection = showJourneyRequestSection;

		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails
				@activityId                 = {{this.activity.id}}
				@journeyRequestId           = {{this.journeyRequest.id}}
				@journeyRequest             = {{this.journeyRequest}}
				@showActivityDetailsModal   = "true"
				@showJourneyRequestSection  = {{this.showJourneyRequestSection}}
				@messagePort                = {{this.messagePort}}
				@updatedActivityData        = {{this.updatedActivityData}}
			/>
		`);
	}

	test('it renders the activity details modal for in progress SR activity', async function (assert) {
		assert.expect(11);

		this.server.get('/api/_/journeys/requests/:reqId/activities/:activityId/journey_data', () => {
			return new Response(200, {}, []);
		});

		await renderComponent({
			_this: this,
			traits: ['withInitiatedSRData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				is_mandatory: false
			}
		});

		assert.equal(ActivityDetails.activityModalHeading, this.intl.t('fs.journeys.journey_requests.activities.activity_details'), "'Activity details' modal heading is as expected");

		assert.ok(ActivityDetails.isActivityActionsMenuBtnVisible, 'Activity actions more button icon is present');

		await ActivityDetails.clickActivityActionsBtn();
		
		assert.notOk(ActivityDetails.isSendReminderMenuIconVisible, 'Send reminder menu item icon should be absent for SR activity');

		assert.ok(ActivityDetails.isSkipActivityIconVisible, 'Skip activity menu item icon is present for non-mandatory activity');

		assert.equal(ActivityDetails.skipActivityLabel, this.intl.t('fs.journeys.journey_requests.activities.skip_activity'), 'Skip activity menu item label is as expected');

		assert.notOk(ActivityDetails.isSendReminderBtnVisible, 'Send reminder button should be absent for SR activity');

		assert.equal(ActivityDetails.detailsSectionHeading, this.intl.t('fs.journeys.journey_requests.activities.details_section'), 'Details section heading is as expected');

		assert.ok(DetailsSection.isActivityDetailsFormVisible, 'Details section content is visible by default');

		assert.notOk(ActivityDetails.isJourneyDataSectionVisible, 'Journey data section is not visible if there is no data associated');

		assert.notOk(ActivityDetails.isTriggersAndConditionsSectionVisible, 'Triggers and conditions section is not visible if there are no triggers or conditions');
	
		assert.notOk(DetailsSection.isUpdateButtonVisible, 'Update button should not be visible for SR activity');
	});

	test('it renders the activity modal for uninitiated, non-mandatory email activity with journey data and trigger', async function (assert) {
		assert.expect(12);

		await renderComponent({
			_this: this,
			traits: ['withEmailData', 'withTrigger'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
				is_mandatory: false
			}
		});

		assert.ok(ActivityDetails.isJourneyDataSectionVisible, 'Journey data section is visible if there is data associated');

		assert.ok(JourneyData.isParagraphFieldVisible, 'Journey data section content is visible by default');

		assert.ok(ActivityDetails.isTriggersAndConditionsSectionVisible, 'Triggers and conditions section is visible if there are triggers associated');

		const triggerAndConditionsAccoridion = ActivityDetails.accordionTriggers.objectAt(2);
		assert.equal(triggerAndConditionsAccoridion.isExpanded, 'false', 'Triggers and conditions section content is hidden by default');

		await ActivityDetails.clickTriggersSection();

		assert.equal(triggerAndConditionsAccoridion.isExpanded, 'true', 'Triggers and conditions section content is visible when accordion is opened');

		assert.notOk(ActivityDetails.isSendReminderMenuIconVisible, 'Send reminder menu item icon should be absent for email activity');

		assert.ok(ActivityDetails.isActivityActionsMenuBtnVisible, 'Activity actions more button icon is present for uninitiated, non-mandatory activity');

		assert.notOk(ActivityDetails.isSendReminderBtnVisible, 'Send reminder button should be absent for email activity');

		await ActivityDetails.clickActivityActionsBtn();

		assert.notOk(ActivityDetails.isSendReminderMenuIconVisible, 'Send reminder menu item icon should be absent for email activity');

		assert.ok(ActivityDetails.isSkipActivityIconVisible, 'Skip activity menu item icon is present for non-mandatory, inprogress email activity');

		assert.equal(ActivityDetails.skipActivityLabel, this.intl.t('fs.journeys.journey_requests.activities.skip_activity'), 'Skip activity menu item label is as expected');

		assert.notOk(DetailsSection.isUpdateButtonVisible, 'Update button should not be visible for email activity');
	});

	test('it should not render both skip and send reminder actions for non-mandatory completed plain task', async function (assert) {
		assert.expect(3);
		
		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.completed,
				is_mandatory: false
			}
		});

		assert.notOk(ActivityDetails.isSendReminderBtnVisible, 'Send reminder button should be absent for non-mandatory task activity');

		assert.notOk(ActivityDetails.isActivityActionsMenuBtnVisible, 'Activity actions more button icon is absent non-mandatory task activity');

		assert.notOk(DetailsSection.isUpdateButtonVisible, 'Update button is absent for completed task activity');
	});

	test('it renders both skip and send reminder enabled actions for non-mandatory in progress plain task', async function (assert) {
		assert.expect(5);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				is_mandatory: false
			}
		});

		await ActivityDetails.clickActivityActionsBtn();

		assert.ok(ActivityDetails.isSendReminderMenuIconVisible, 'Send reminder menu item icon is present for task activity');

		assert.notOk(ActivityDetails.isSendReminderMenuItemDisabled, 'Send reminder menu item is enabled for in progress activity');

		assert.ok(ActivityDetails.isSkipActivityIconVisible, 'Skip activity menu item icon is present for non-mandatory task activity');

		assert.notOk(ActivityDetails.isSkipActivityMenuItemDisabled, 'Skip activity menu item is enabled for in progress activity');

		assert.ok(DetailsSection.isUpdateButtonVisible, 'Update button is visible for task activity');
	});

	test('it should show only send reminder button for mandatory plain task', async function (assert) {
		assert.expect(2);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				is_mandatory: true
			}
		});

		assert.ok(ActivityDetails.isSendReminderBtnVisible, 'Send reminder button should be present for mandatory task activity');

		assert.notOk(ActivityDetails.isActivityActionsMenuBtnVisible, "Activity actions more button icon is absent for mandatory task activity as it can't be skipped");
	});

	test('it should not show skip and send reminder actions for mandatory task activity with no assignee', async function (assert) {
		assert.expect(2);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			includeAssignee: false,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
				is_mandatory: true
			}
		});

		assert.notOk(ActivityDetails.isSendReminderBtnVisible, 'Send reminder button is absent if task is not assigned to user');

		assert.notOk(ActivityDetails.isActivityActionsMenuBtnVisible, "Activity actions more button icon is absent for mandatory task activity as it can't be skipped");
	});

	test('it should show only skip option for non-mandatory task activity with no assignee', async function (assert) {
		assert.expect(2);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			includeAssignee: false,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
				is_mandatory: false
			}
		});

		assert.notOk(ActivityDetails.isSendReminderBtnVisible, 'Send reminder button is absent if task is not assigned to user');

		assert.ok(ActivityDetails.isActivityActionsMenuBtnVisible, "Activity actions more button icon is present for non-mandatory task activity as it can be skipped");
	});

	test("it should not show update button if the user doesn't have edit privilege", async function (assert) {
		assert.expect(2);

		this.journeyRequestService.initializePrivileges([]);
		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			includeAssignee: false,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
				is_mandatory: false
			}
		});

		assert.notOk(DetailsSection.isUpdateButtonVisible, "Update button should not be visible for task activity if user doesn't have edit access");

		assert.ok(ActivityDetails.isModalCancelBtnVisible, "Cancel button is visible for task activity even if user doesn't have edit access");
	});

	test('it should display error toaster if skip activity API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				is_mandatory: false
			}
		});

		this.server.post('/api/_/journeys/requests/:reqId/activities/:activityId/skip', {}, 500);
		await ActivityDetails.clickActivityActionsBtn();
		await ActivityDetails.clickSkipActivityMenuItem();

		assert.ok(errorFlashSpy.calledOnce, 'Skip activity error toaster message is displayed');
	});

	test('it should display error toaster if fetch activity details API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');
		this.server.get('/api/_/journeys/requests/:reqId/activities/:id', {}, 500);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				is_mandatory: false
			}
		});

		assert.ok(errorFlashSpy.calledOnce, 'Activity details fetch api error toaster message is displayed');
	});

	test('it should be able to open the underlying entity details of an activity within the modal', async function (assert) {
		assert.expect(6);

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.equal(DetailsSection.activityTitleWithRedirect, this.activity.data.title, 'Activity title with redirect option is as expected if activity is initiated');

		assert.notOk(ActivityDetails.isBackButtonVisible, 'Back button is not visible when an activity details view is open');

		await DetailsSection.clickActivityTitleWithRedirect();

		assert.ok(ActivityDetails.isBackButtonVisible, 'Back button is visible when an underlying task entity details are open');

		assert.equal(FormEntity.formHeading, `#${this.activity.data.humanDisplayId}`, 'Task heading is visible as expected');

		await ActivityDetails.clickBackButton();

		assert.notOk(FormEntity.isFormHeadingVisible, 'Task heading is not visible as expected');

		assert.ok(DetailsSection.isActivityTitleRedirectable, 'Redirectable activity title is displayed again under details section');
	});

	test('it should display error toaster if fetch journey data API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');
		this.server.get('/api/_/journeys/requests/:reqId/activities/:activityId/journey_data', {}, 500);

		await renderComponent({
			_this: this,
			traits: ['withInitiatedSRData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				is_mandatory: false
			}
		});

		assert.ok(errorFlashSpy.calledOnce, 'Journey data fetch api error toaster message is displayed');
	});

	test('it should show form task details without redirection if the form contains only data form', async function (assert) {
		assert.expect(2);

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.equal(DetailsSection.activityTitleWithRedirect, this.activity.data.title, 'Form task title with redirect option is present as expected');

		assert.notOk(DetailsSection.isRedirectIconVisible, 'Redirect icon is not present for form task with only data form');
	});

	test('it should display error toaster if fetch task form API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger');
		this.server.get('/api/_/employee_journeys/tasks/:taskId/form', {}, 500);

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.ok(errorFlashSpy.calledOnce, 'Task form config fetch api error toaster message is displayed');
	});

	// --- postMessageToReact / MessagePort integration ---
	test('TC-61802841: Verify changes to Status reflect when activity is skipped and messagePort is provided', async function (assert) {
		assert.expect(2);
		const postMessageStub = getSinonContext().stub();
		const mockMessagePort = { postMessage: postMessageStub };

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress, is_mandatory: false },
			messagePort: mockMessagePort
		});

		await ActivityDetails.clickActivityActionsBtn();
		await ActivityDetails.clickSkipActivityMenuItem();

		assert.ok(postMessageStub.calledOnce, 'messagePort.postMessage was called once');
		const payload = postMessageStub.firstCall.args[0];
		assert.deepEqual(
			{ action: payload.action, type: payload.payload?.type, status: payload.payload?.updatedValues?.status },
			{ action: 'dataShared', type: 'journey-activity-updated', status: JOURNEY_ENTITY_STATUS_MAP.skip_in_progress },
			'Status change (SKIP_IN_PROGRESS) is sent to React via postMessage'
		);
	});

	test('it does not throw when messagePort is not provided and skip activity succeeds', async function (assert) {
		assert.expect(1);
		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress, is_mandatory: false }
		});

		await ActivityDetails.clickActivityActionsBtn();
		await ActivityDetails.clickSkipActivityMenuItem();

		assert.ok(true, 'Skip activity completes without error when messagePort is not provided');
	});

	test('TC-61802861: Validate user is able to perform all activity updates from the activity details pane from list view', async function (assert) {
		assert.expect(8);
		const postMessageStub = getSinonContext().stub();
		const mockMessagePort = { postMessage: postMessageStub };

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				due_date: '2025-01-27T00:00:00+05:30'
			},
			includeAssignee: true,
			messagePort: mockMessagePort
		});

		await settled();

		// 1. Update assignee
		await clickTrigger('[data-test-field-name="assigneeId"]');
		await typeInSearch('[data-test-field-name="assigneeId"]', 'Aaron');
		await settled();
		await selectChoose('[data-test-field-name="assigneeId"]', '.ember-power-select-option', 0);
		await DetailsSection.clickUpdateBtn();

		assert.ok(postMessageStub.calledOnce, 'messagePort.postMessage was called after assignee update');
		let payload = postMessageStub.firstCall.args[0];
		assert.equal(payload.payload?.type, 'journey-activity-updated', 'Payload type is journey-activity-updated');
		const hasAssigneeUpdate = payload.payload?.updatedValues?.assigneeId !== undefined
			|| payload.payload?.updatedValues?.assignee !== undefined;
		assert.ok(hasAssigneeUpdate, 'Assigned to change is sent to React via postMessage');

		// 2. Update due date
		run(() => {
			this.activity.set('dueDate', '2025-02-15T00:00:00+05:30');
		});
		await settled();
		await DetailsSection.clickUpdateBtn();

		assert.ok(postMessageStub.calledTwice, 'messagePort.postMessage was called after due date update');
		payload = postMessageStub.secondCall.args[0];
		assert.notStrictEqual(payload.payload?.updatedValues?.dueDate, undefined, 'Due date change is sent to React via postMessage');
		const dueDateSent = payload.payload.updatedValues.dueDate;
		assert.ok(
			this.moment.moment(dueDateSent).isSame(this.moment.moment('2025-02-15T00:00:00+05:30')),
			'Updated due date value is sent to React'
		);

		// 3. Mark task complete
		await DetailsSection.clickActivityTitleWithRedirect();
		const markCompleteBtn = document.querySelector('[data-test-id="mark-complete-btn"]');
		if (markCompleteBtn) {
			markCompleteBtn.click();
		}
		await settled();

		assert.ok(postMessageStub.calledThrice, 'messagePort.postMessage was called after marking task complete');
		payload = postMessageStub.thirdCall.args[0];
		assert.equal(
			payload?.payload?.updatedValues?.status,
			JOURNEY_ENTITY_STATUS_MAP.completed,
			'Status change (COMPLETED) for task is sent to React via postMessage'
		);
	});

	test('TC-61802841: Verify changes to Status reflect when plain task is marked complete and messagePort is provided', async function (assert) {
		assert.expect(2);
		const postMessageStub = getSinonContext().stub();
		const mockMessagePort = { postMessage: postMessageStub };

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			messagePort: mockMessagePort
		});

		await DetailsSection.clickActivityTitleWithRedirect();
		const markCompleteBtn = document.querySelector('[data-test-id="mark-complete-btn"]');
		if (markCompleteBtn) {
			markCompleteBtn.click();
		}
		await settled();

		assert.ok(postMessageStub.calledOnce, 'messagePort.postMessage was called after marking task complete');
		const payload = postMessageStub.calledOnce ? postMessageStub.firstCall.args[0] : null;
		assert.equal(
			payload?.payload?.updatedValues?.status,
			JOURNEY_ENTITY_STATUS_MAP.completed,
			'Status change (COMPLETED) for task is sent to React via postMessage'
		);
	});

	test('TC-61802840: Verify changes to Assigned to reflect when assignee is updated and messagePort is provided', async function (assert) {
		assert.expect(3);
		const postMessageStub = getSinonContext().stub();
		const mockMessagePort = { postMessage: postMessageStub };

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			includeAssignee: true,
			messagePort: mockMessagePort
		});

		await settled();
		await clickTrigger('[data-test-field-name="assigneeId"]');
		await typeInSearch('[data-test-field-name="assigneeId"]', 'Aaron');
		await settled();
		await selectChoose('[data-test-field-name="assigneeId"]', '.ember-power-select-option', 0);

		await DetailsSection.clickUpdateBtn();

		assert.ok(postMessageStub.calledOnce, 'messagePort.postMessage was called after assignee update');
		const payload = postMessageStub.firstCall.args[0];
		assert.equal(payload.payload?.type, 'journey-activity-updated', 'Payload type is journey-activity-updated');
		const hasAssigneeUpdate = payload.payload?.updatedValues?.assigneeId !== undefined
			|| payload.payload?.updatedValues?.assignee !== undefined;
		assert.ok(hasAssigneeUpdate, 'Assigned to change is sent to React via postMessage (assigneeId or assignee in payload)');
	});

	test('TC-61802842: Verify changes to Due Date reflect when due date is updated and messagePort is provided', async function (assert) {
		assert.expect(4);
		const postMessageStub = getSinonContext().stub();
		const mockMessagePort = { postMessage: postMessageStub };

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				due_date: '2025-01-27T00:00:00+05:30'
			},
			includeAssignee: true,
			messagePort: mockMessagePort
		});

		await settled();
		await clickTrigger('[data-test-field-name="assigneeId"]');
		await typeInSearch('[data-test-field-name="assigneeId"]', 'Aaron');
		await settled();
		await selectChoose('[data-test-field-name="assigneeId"]', '.ember-power-select-option', 0);

		run(() => {
			this.activity.set('dueDate', '2025-02-15T00:00:00+05:30');
		});
		await settled();

		await DetailsSection.clickUpdateBtn();

		assert.ok(postMessageStub.calledOnce, 'messagePort.postMessage was called after activity update with due date change');
		const payload = postMessageStub.firstCall.args[0];
		assert.equal(payload.payload?.type, 'journey-activity-updated', 'Payload type is journey-activity-updated');
		const hasDueDateUpdate = payload.payload?.updatedValues?.dueDate !== undefined;
		assert.ok(hasDueDateUpdate, 'Due date change is sent to React via postMessage (dueDate in updatedValues)');
		const dueDateSent = payload.payload.updatedValues.dueDate;
		assert.ok(
			this.moment.moment(dueDateSent).isSame(this.moment.moment('2025-02-15T00:00:00+05:30')),
			'Updated due date value is sent to React'
		);
	});

	test('TC-61802841: Verify changes to Status reflect when form task is submitted and messagePort is provided', async function (assert) {
		assert.expect(2);
		const postMessageStub = getSinonContext().stub();
		const mockMessagePort = { postMessage: postMessageStub };

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			messagePort: mockMessagePort
		});

		await DetailsSection.clickActivityTitleWithRedirect();
		await settled();
		run(() => {
			this.activity.set('isFormDataChanged', true);
			this.activity.validate = function () {
				return Promise.resolve({ validations: { isValid: true } });
			};
		});

		const submitBtn = document.querySelector('[data-test-id="task-form-submit-btn"]');
		if (submitBtn && !submitBtn.disabled) {
			submitBtn.click();
		}
		await settled();

		assert.ok(postMessageStub.calledOnce, 'messagePort.postMessage was called after form submit');
		const payload = postMessageStub.calledOnce ? postMessageStub.firstCall.args[0] : null;
		assert.equal(
			payload?.payload?.updatedValues?.status,
			JOURNEY_ENTITY_STATUS_MAP.completed,
			'Status change (COMPLETED) for form is sent to React via postMessage'
		);
	});

	// --- Journey Request section ---
	test('it does not show Journey Request section when showJourneyRequestSection is false', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/journeys/requests/:reqId/activities/:activityId/journey_data', () => new Response(200, {}, []));

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			showJourneyRequestSection: false
		});

		assert.notOk(ActivityDetails.isJourneyRequestSectionHeadingVisible, 'Journey Request section heading is not visible');
	});

	test('it shows Journey Request section with heading, content, title, display id, navigation and initiator/initiated on when showJourneyRequestSection is true', async function (assert) {
		assert.expect(7);
		this.server.get('/api/_/journeys/requests/:reqId/activities/:activityId/journey_data', () => new Response(200, {}, []));

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			showJourneyRequestSection: true
		});

		await settled();

		assert.ok(ActivityDetails.isJourneyRequestSectionHeadingVisible, 'Journey Request section heading is visible');
		assert.equal(
			ActivityDetails.journeyRequestSectionHeadingText,
			this.intl.t('fs.journeys.journey_requests.activities.journey_request_section'),
			'Journey Request section heading text is correct'
		);
		assert.ok(ActivityDetails.isJourneyRequestSectionContentVisible, 'Journey Request section content is visible');
		assert.ok(ActivityDetails.journeyRequestTitleText?.length > 0, 'Journey request title is displayed');
		assert.ok(ActivityDetails.journeyRequestDisplayIdText?.includes('#'), 'Display ID is shown with # prefix');
		assert.ok(ActivityDetails.isJourneyRequestRedirectBtnVisible, 'Navigate to journey request button is visible');
		const hasInitiatorOrInitiatedLabel = document.querySelector('[data-test-id="initiator-label"]') !== null
			|| document.querySelector('[data-test-id="initiated-on-label"]') !== null;
		assert.ok(hasInitiatorOrInitiatedLabel, 'Initiator or initiated on label is present');
	});

	test('it calls openUrl with journey-request and displayId when Journey Request section navigate button is clicked', async function (assert) {
		assert.expect(3);
		this.server.get('/api/_/journeys/requests/:reqId/activities/:activityId/journey_data', () => new Response(200, {}, []));
		getSinonContext().stub(commonUtils, 'openUrl');

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			showJourneyRequestSection: true
		});

		await settled();

		assert.ok(ActivityDetails.isJourneyRequestRedirectBtnVisible, 'Journey Request redirect button is visible');
		await ActivityDetails.clickJourneyRequestRedirectBtn();

		assert.ok(commonUtils.openUrl.calledOnce, 'openUrl was called once');
		assert.deepEqual(
			commonUtils.openUrl.firstCall.args,
			['journey-request', this.journeyRequest.displayId, true],
			'openUrl was called with journey-request, displayId and openInNewTab true'
		);
	});

	test('Component updates activity status when displayId matches during RTS updates', async function (assert) {
		assert.expect(2);
		const DISPLAY_ID = 42;

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				display_id: DISPLAY_ID
			},
		});

		await settled();

		assert.equal(this.activity.status, JOURNEY_ENTITY_STATUS_MAP.in_progress, 'Initial status is in_progress');

		run(() => {
			this.set('updatedActivityData', {
				displayId: DISPLAY_ID,
				updatedValues: { status: JOURNEY_ENTITY_STATUS_MAP.completed }
			});
		});
		await settled();

		assert.equal(this.activity.status, JOURNEY_ENTITY_STATUS_MAP.completed, 'Status updated when displayId matches');
	});

	test('postMessageToReact sends assignee: null when assignee is cleared and messagePort is provided', async function (assert) {
		assert.expect(3);
		const postMessageStub = getSinonContext().stub();
		const mockMessagePort = { postMessage: postMessageStub };

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: { status: JOURNEY_ENTITY_STATUS_MAP.in_progress },
			includeAssignee: true,
			messagePort: mockMessagePort
		});

		await settled();

		// Select an assignee first to enable the Update button (sets isFieldUpdated)
		await clickTrigger('[data-test-field-name="assigneeId"]');
		await typeInSearch('[data-test-field-name="assigneeId"]', 'Aaron');
		await settled();
		await selectChoose('[data-test-field-name="assigneeId"]', '.ember-power-select-option', 0);
		await settled();

		// Clear assignee programmatically (assignee field has allowClear: false, so we set model directly)
		run(() => {
			this.activity.set('assigneeId', null);
		});
		await settled();

		await DetailsSection.clickUpdateBtn();

		assert.ok(postMessageStub.calledOnce, 'messagePort.postMessage was called after clearing assignee');
		const payload = postMessageStub.firstCall.args[0];
		assert.equal(payload.payload?.type, 'journey-activity-updated', 'Payload type is journey-activity-updated');
		assert.strictEqual(
			payload.payload?.updatedValues?.assignee,
			null,
			'assignee: null is sent to React when assignee is cleared (covers assigneeId === null branch)'
		);
	});
});
