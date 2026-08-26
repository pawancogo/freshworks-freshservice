import { module, skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import DetailsSection from 'freshservice/tests/pages/components/module-journey/activity-details/activity-details-section';
import { JOURNEY_ENTITY_STATUS_MAP, JOURNEY_REQUEST_PRIVILEGES } from 'freshservice/constants/module-journeys';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

module('Integration | Component | module-journeys/request-details/activity-details/details-section', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.moment = this.owner.lookup('service:moment');
		this.moment.setLocale('en');
		this.journeyRequestService = this.owner.lookup('service:journey-request');
		this.journeyRequestService.initializePrivileges([JOURNEY_REQUEST_PRIVILEGES.EDIT]);
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
		this.owner.destroy('service:moment');
		this.owner.destroy('service:currentAccount');
	});

	async function renderComponent({ _this, traits, includeAssignee, options = {}, hasAccessToViewSR = true, showFetchTicketApiError = false, isUnderlyingEntityNotCreatedOrDeleted = false }) {
		const activityJson = _this.server.create('journey-request-activity', ...traits, options);
		_this.store.pushPayload({ 'journey-request-activity': activityJson });
		_this.activity = _this.store.peekRecord('journey-request-activity', activityJson.id);
		_this.hasAccessToViewSR = hasAccessToViewSR;
		_this.handleActivityTitleClick = () => {};
		_this.showFetchTicketApiError = showFetchTicketApiError;
		_this.isUnderlyingEntityNotCreatedOrDeleted = isUnderlyingEntityNotCreatedOrDeleted;

		if (includeAssignee) {
			const assignee = _this.server.create('user');
			_this.activity.assigneeId = {
				id: assignee.id,
				value: assignee.name,
				details: `${assignee.name} ${assignee.email}`,
				email: assignee.email
			};
			_this.activity.data.assignee = assignee;
		}

		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails::DetailsSection
				@activity                            = {{this.activity}}
				@footerTargetId                      = "activity-edit-form-footer"
				@journeyRequestId                    = "1"
				@hasAccessToViewSR                   = {{this.hasAccessToViewSR}}
				@handleActivityTitleClick            = {{this.handleActivityTitleClick}}
				@showFetchTicketApiError             = {{this.showFetchTicketApiError}}
				@isUnderlyingEntityNotCreatedOrDeleted = {{this.isUnderlyingEntityNotCreatedOrDeleted}}
      />
			<div id="activity-edit-form-footer"></div>
			`);
	}

	test('it renders the basic details of an email activity which is not initiated', async function (assert) {
		assert.expect(16);

		await renderComponent({
			_this: this,
			traits: ['withEmailData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
				due_date: null,
				is_mandatory: true
			}
		});

		assert.equal(DetailsSection.assignedToLabel, this.intl.t('fs.journeys.journey_requests.activities.assigned_to'), "Assigned to label is correct");

		assert.equal(DetailsSection.emptyAssignedToValue, "-", "Assignee is absent as expected");

		assert.equal(DetailsSection.emptyDueDateLabel, this.intl.t('fs.journeys.journey_requests.activities.due_date'), "Due date label is correct");

		assert.equal(DetailsSection.emptyDueDateValue, "-", "Due date is absent as expected");

		assert.ok(DetailsSection.isDueDateCalendarIconVisible, "Due date calendar icon is present");

		assert.equal(DetailsSection.statusLabel, this.intl.t('fs.journeys.journey_requests.activity_headers.status'), "Status label is correct");

		assert.equal(DetailsSection.statusValue, this.activity.statusLabel, "'To be initiated' status is displayed");

		assert.equal(DetailsSection.typeLabel, this.intl.t('fs.journeys.journey_requests.activity_headers.type'), "Type label is correct");

		assert.ok(DetailsSection.isTypeIconVisible, 'Activity type icon is present');

		assert.equal(DetailsSection.typeValue, this.activity.typeIconLabelInfo.label, "'Email' activity type is displayed");

		assert.equal(DetailsSection.mandatoryCheckboxLabel, this.intl.t('fs.journeys.journey_requests.activities.mandatory_activity'), "Mandatory activity checkbox label is correct");

		assert.ok(DetailsSection.isMandatoryChecked, "Mandatory checkbox is checked");

		assert.ok(DetailsSection.isTypeIconCardVisible, 'Activity type icon is present in activity card');

		assert.equal(DetailsSection.pendingActivityTitle, this.activity.data.title, 'Activity title is present as plain text');

		assert.notOk(DetailsSection.isActivityTitleRedirectable, 'Activity title with redirect option is absent if activity is not initiated');

		assert.notOk(DetailsSection.isCardAssignedToLabelVisible, 'Activity assignee is absent for to be initiated email type activity');
	});

	test('it renders the basic details of an email activity which is initiated', async function (assert) {
		assert.expect(9);

		await renderComponent({
			_this: this,
			traits: ['withEmailData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.completed,
				due_date: null,
				is_mandatory: false
			}
		});

		assert.equal(DetailsSection.emptyAssignedToValue, "-", "Assignee is absent as expected");

		assert.equal(DetailsSection.emptyDueDateValue, "-", "Due date is absent as expected");

		assert.equal(DetailsSection.statusValue, this.activity.statusLabel, "'Completed' status is displayed");

		assert.notOk(DetailsSection.isMandatoryChecked, "Mandatory checkbox is unchecked");

		assert.notOk(DetailsSection.isPendingActivityTitle, 'Activity title is not present as plain text');

		assert.ok(DetailsSection.isActivityTitleRedirectable, 'Activity title with redirect option is present if activity is initiated');

		assert.equal(DetailsSection.activityTitleWithRedirect, this.activity.data.title, 'Activity title is present');

		assert.notOk(DetailsSection.isRedirectIconVisible, 'Redirect icon is not visible for initiated email activity');

		assert.notOk(DetailsSection.isCardAssignedToLabelVisible, 'Activity assignee is absent even for completed email type activity');
	});

	test('it renders the basic details of SR activity which is not initiated but has assigned agent', async function (assert) {
		assert.expect(7);

		await renderComponent({
			_this: this,
			traits: ['withUninitiatedSRDataAndAssignee'],
			includeAssignee: true,
			options: {
				due_date: null
			}
		});

		const ticketAssignedToValue = `${this.activity.data.group.name} / ${this.activity.data.responder.name}`;
		assert.equal(DetailsSection.ticketAssignedToValue, ticketAssignedToValue, "Assigned agent group and agent name is as expected");

		assert.equal(DetailsSection.emptyDueDateValue, "-", "Due date is absent as expected");

		assert.equal(DetailsSection.typeValue, this.activity.typeIconLabelInfo.label, "'Service Request' activity type is displayed");

		assert.equal(DetailsSection.pendingActivityTitle, this.activity.data.title, 'Activity title is present as plain text without redirection');

		assert.notOk(DetailsSection.isActivityTitleRedirectable, 'Activity title with redirect option is absent if activity is not initiated');

		assert.ok(DetailsSection.isCardAssignedToLabelVisible, 'Activity assigned to label is present for uninitiated SR type activity');

		assert.equal(DetailsSection.cardAssignedToValue, this.activity.data.assignee.name, 'Agent name is present if uninitiated SR has agent assigned');
	});

	test('it renders the basic details of SR activity which is not initiated but has agent group assigned', async function (assert) {
		assert.expect(4);

		await renderComponent({
			_this: this,
			traits: ['withUninitiatedSRDataAndAgentGroup'],
			options: {
				due_date: null
			}
		});

		const ticketAssignedToValue = `${this.activity.data.group.name} / ${this.intl.t('fs.common.none')}`;
		assert.equal(DetailsSection.ticketAssignedToValue, ticketAssignedToValue, "Assigned agent group name is present as expected");

		assert.equal(DetailsSection.emptyDueDateValue, "-", "Due date is absent as expected");

		assert.equal(DetailsSection.pendingActivityTitle, this.activity.data.title, 'Activity title is present as plain text without redirection');

		assert.equal(DetailsSection.cardAssignedToValue, this.activity.data.group.name, 'Agent group name is rendered if uninitiated SR has agent group assigned');
	});

	test('it renders the basic details of SR activity which is not initiated but has no agent group assigned', async function (assert) {
		assert.expect(4);

		await renderComponent({
			_this: this,
			traits: ['withUninitiatedSRDataAndNoAgentGroup'],
			options: {
				due_date: null
			}
		});

		assert.equal(DetailsSection.ticketAssignedToValue, this.intl.t('fs.common.none'), "Assigned agent group and agent name are not present");

		assert.equal(DetailsSection.emptyDueDateValue, "-", "Due date is absent as expected");

		assert.equal(DetailsSection.pendingActivityTitle, this.activity.data.title, 'Activity title is present as plain text without redirection');

		assert.equal(DetailsSection.cardAssignedToValue, "--", 'Assigned to value is empty as there is no agent or agent group assigned');
	});

	test('it renders the basic details of an in progress SR activity', async function (assert) {
		assert.expect(12);

		await renderComponent({
			_this: this,
			traits: ['withInitiatedSRData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		const ticketAssignedToValue = `${this.intl.t('fs.common.none')} / ${this.activity.data.responder.name}`;
		assert.equal(DetailsSection.ticketAssignedToValue, ticketAssignedToValue, "Assigned agent name is present in disabled state");

		assert.equal(DetailsSection.dueDateFieldLabel, this.intl.t('fs.journeys.journey_requests.activities.due_date'), 'Due date field label is as expected');

		const formattedDueDate = this.moment.moment(this.activity.dueDate).format(helpdeskDateFormats[this.currentAccount.dateFormat]);
		assert.equal(DetailsSection.dueDateFieldValue, formattedDueDate, "Due date field value is as expected");

		assert.ok(DetailsSection.isDueDateFieldDisabled, 'Due date is disabled even for initiated SR activity');

		assert.notOk(DetailsSection.isPendingActivityTitle, 'Activity title is not present as plain text without redirection');

		assert.equal(DetailsSection.activityTitleWithRedirect, this.activity.data.title, 'Activity title with redirect option is as expected if activity is initiated');

		assert.ok(DetailsSection.isRedirectIconVisible, 'Redirect icon is present for SR type activity');

		assert.notOk(DetailsSection.isActivityRedirectionDisabled, 'SR redirection is enabled');

		assert.equal(DetailsSection.requesterLabel, `${this.intl.t('fs.common.requester')}:`, 'Requester label is as expected for initiated SR');

		assert.equal(DetailsSection.requesterName, this.activity.data.requester.name, 'Requester name is as expected for initiated SR');

		assert.equal(DetailsSection.requestedForLabel, `${this.intl.t('fs.form.requested_for')}:`, 'Requested For label is as expected for initiated SR');

		assert.equal(DetailsSection.requestedForName, this.activity.data.requestedFor.name, 'Requested For name is as expected for initiated SR');
	});

	test('it renders the in progress SR activity with disabled redirection and warning message if user doesnt have SR view access', async function (assert) {
		assert.expect(6);

		await renderComponent({
			_this: this,
			traits: ['withInitiatedSRData'],
			includeAssignee: true,
			hasAccessToViewSR: false,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.notOk(DetailsSection.isPendingActivityTitle, 'Activity title is not present as plain text without redirection');

		assert.equal(DetailsSection.activityTitleWithRedirect, this.activity.data.title, 'Activity title with redirect option is as expected if activity is initiated');

		assert.ok(DetailsSection.isRedirectIconVisible, 'Redirect icon is present for SR type activity');

		assert.ok(DetailsSection.isActivityRedirectionDisabled, "SR redirection is disabled if user doesn't have privilege");

		assert.ok(DetailsSection.isSRViewDisabledAlertIconVisible, "SR view disabled alert icon is present");

		assert.equal(DetailsSection.srViewDisabledMsg, this.intl.t("fs.journeys.journey_requests.activities.sr_permission_denied_msg"), 'SR view disabled warning message is as expected');
	});

	test('it renders the in progress SR activity with disabled redirection and warning message if showFetchTicketApiError is true', async function (assert) {
		assert.expect(6);

		await renderComponent({
			_this: this,
			traits: ['withInitiatedSRData'],
			includeAssignee: true,
			showFetchTicketApiError: true,
			hasAccessToViewSR: false,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.notOk(DetailsSection.isPendingActivityTitle, 'Activity title is not present as plain text without redirection');

		assert.equal(DetailsSection.activityTitleWithRedirect, this.activity.data.title, 'Activity title with redirect option is as expected if activity is initiated');

		assert.ok(DetailsSection.isRedirectIconVisible, 'Redirect icon is present for SR type activity');

		assert.ok(DetailsSection.isActivityRedirectionDisabled, "SR redirection is disabled if fetch ticket details api has failed");

		assert.ok(DetailsSection.isSRViewDisabledAlertIconVisible, "SR view disabled alert icon is present");

		assert.equal(DetailsSection.srViewDisabledMsg, this.intl.t("fs.journeys.journey_requests.activities.sr_api_failure_msg"), 'SR API failure message is as expected');
	});

	test('it renders the basic details of plain task activity which is not initiated', async function (assert) {
		assert.expect(16);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
				due_date: null,
				is_mandatory: true
			}
		});

		assert.equal(DetailsSection.assignedToLabel, this.intl.t('fs.journeys.journey_requests.activities.assigned_to'), "Assigned to label is correct");

		assert.equal(DetailsSection.emptyAssignedToValue, "-", "Assignee is absent as expected");

		assert.equal(DetailsSection.dueDateFieldLabel, this.intl.t('fs.journeys.journey_requests.activities.due_date'), "Due date label is correct");

		assert.equal(DetailsSection.dueDateFieldValue, "", "Due date is absent as expected");

		assert.equal(DetailsSection.statusLabel, this.intl.t('fs.journeys.journey_requests.activity_headers.status'), "Status label is correct");

		assert.equal(DetailsSection.statusValue, this.activity.statusLabel, "'To be initiated' status is displayed");

		assert.equal(DetailsSection.typeLabel, this.intl.t('fs.journeys.journey_requests.activity_headers.type'), "Type label is correct");

		assert.ok(DetailsSection.isTypeIconVisible, 'Activity type icon is present');

		assert.equal(DetailsSection.typeValue, this.activity.typeIconLabelInfo.label, "'Task' activity type is displayed");

		assert.equal(DetailsSection.mandatoryCheckboxLabel, this.intl.t('fs.journeys.journey_requests.activities.mandatory_activity'), "Mandatory activity checkbox label is correct");

		assert.ok(DetailsSection.isMandatoryChecked, "Mandatory checkbox is checked");

		assert.ok(DetailsSection.isTypeIconCardVisible, 'Activity type icon is present in activity card');

		assert.equal(DetailsSection.pendingActivityTitle, this.activity.data.title, 'Activity title is present as plain text');

		assert.notOk(DetailsSection.isActivityTitleRedirectable, 'Activity title with redirect option is absent if activity is not initiated');

		assert.equal(DetailsSection.cardAssignedToLabel, `${this.intl.t('fs.journeys.journey_requests.activities.assigned_to')}:`, 'Assigned to label is as expected in activity card');

		assert.equal(DetailsSection.cardAssignedToValue, '--', 'Activity assignee is absent for to be initiated plain task type activity');
	});

	test('it renders the basic details of plain task activity which is not initiated and has assignee and due date', async function (assert) {
		assert.expect(5);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated
			}
		});

		assert.notOk(DetailsSection.isAssignedToDisabled, 'Assignee is enabled for plain task if user has edit privilege');

		assert.equal(DetailsSection.assignedToValue, this.activity.assigneeId.value, "Assignee name is present as expected");

		const formattedDueDate = this.moment.moment(this.activity.dueDate).format(helpdeskDateFormats[this.currentAccount.dateFormat]);
		assert.equal(DetailsSection.dueDateFieldValue, formattedDueDate, "Due date field value is as expected");

		assert.equal(DetailsSection.cardAssignedToLabel, `${this.intl.t('fs.journeys.journey_requests.activities.assigned_to')}:`, 'Assigned to label is as expected in activity card');

		assert.equal(DetailsSection.cardAssignedToValue, this.activity.data.assignee.name, 'Activity assignee name is displayed for to be initiated plain task type activity which has assignee');
	});

	test('it renders the basic details of a plain task activity which is initiated', async function (assert) {
		assert.expect(7);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.notOk(DetailsSection.isAssignedToDisabled, 'Assignee is enabled for plain task if user has edit privilege');

		assert.equal(DetailsSection.assignedToValue, this.activity.assigneeId.value, "Assignee name is present as expected");

		const formattedDueDate = this.moment.moment(this.activity.dueDate).format(helpdeskDateFormats[this.currentAccount.dateFormat]);
		assert.equal(DetailsSection.dueDateFieldValue, formattedDueDate, "Due date field value is as expected");

		assert.notOk(DetailsSection.isPendingActivityTitle, 'Activity title is not present as plain text without redirection');

		assert.equal(DetailsSection.activityTitleWithRedirect, this.activity.data.title, 'Activity title with redirect option is as expected if activity is initiated');

		assert.notOk(DetailsSection.isActivityRedirectionDisabled, 'Plain task activity redirection is enabled');

		assert.equal(DetailsSection.cardAssignedToValue, this.activity.data.assignee.name, 'Activity assignee name is displayed for initiated plain task type activity which has assignee');
	});

	test("it renders the basic details of a plain task activity which is initiated but doesn't have assignee or due date", async function (assert) {
		assert.expect(6);

		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				due_date: null
			}
		});

		assert.equal(DetailsSection.assignedToLabel, this.intl.t('fs.journeys.journey_requests.activities.assigned_to'), "Assigned to label is correct");

		assert.equal(DetailsSection.emptyAssignedToValue, "-", "Assignee is absent as expected");

		assert.equal(DetailsSection.dueDateFieldLabel, this.intl.t('fs.journeys.journey_requests.activities.due_date'), "Due date label is correct");

		assert.equal(DetailsSection.dueDateFieldValue, "", "Due date is absent as expected");

		assert.equal(DetailsSection.cardAssignedToLabel, `${this.intl.t('fs.journeys.journey_requests.activities.assigned_to')}:`, 'Assigned to label is as expected in activity card');

		assert.equal(DetailsSection.cardAssignedToValue, "--", 'Assigned to value is empty as there is no user assigned');
	});

	test("it renders the in progress plain task activity in disabled state if user does't have edit privilege", async function (assert) {
		assert.expect(4);

		this.journeyRequestService.initializePrivileges([]);
		await renderComponent({
			_this: this,
			traits: ['withPlainTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
			}
		});

		assert.ok(DetailsSection.isAssignedToDisabled, "Assigned To field is disabled for plain task if user doesn't have edit privilege");

		assert.equal(DetailsSection.assignedToValue, this.activity.assigneeId.value, "Assignee name is present as expected");

		const formattedDueDate = this.moment.moment(this.activity.dueDate).format(helpdeskDateFormats[this.currentAccount.dateFormat]);
		assert.equal(DetailsSection.dueDateFieldValue, formattedDueDate, "Due date field value is as expected");

		assert.ok(DetailsSection.isDueDateFieldDisabled, "Due date field is disabled for plain task if user doesn't have edit privilege");
	});

	test('it shows approval_not_created empty state when approval activity is not created (to_be_initiated)', async function (assert) {
		assert.expect(1);

		await renderComponent({
			_this: this,
			traits: ['withApprovalData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated
			},
			isUnderlyingEntityNotCreatedOrDeleted: true
		});

		assert.equal(
			DetailsSection.emptyStateMsg,
			this.intl.t('fs.journeys.journey_requests.activities.approval_not_created'),
			'Shows approval yet to be created message'
		);
	});

	test('it shows approval_is_deleted empty state when approval activity underlying entity is deleted', async function (assert) {
		assert.expect(1);

		await renderComponent({
			_this: this,
			traits: ['withApprovalData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.completed
			},
			isUnderlyingEntityNotCreatedOrDeleted: true
		});

		assert.equal(
			DetailsSection.emptyStateMsg,
			this.intl.t('fs.journeys.journey_requests.activities.approval_is_deleted'),
			'Shows approval has been deleted message'
		);
	});

	test('it hides assignee field and card assignee for approval activity', async function (assert) {
		assert.expect(4);

		await renderComponent({
			_this: this,
			traits: ['withApprovalData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.equal(DetailsSection.typeValue, this.activity.typeIconLabelInfo.label, "'Approval' activity type is displayed");
		assert.notOk(DetailsSection.isCardAssignedToLabelVisible, 'Card assignee section is hidden for approval activity');
		assert.notOk(DetailsSection.isUpdateButtonVisible, 'Update button is hidden for approval activity');
		const assigneeField = document.querySelector('[data-test-field-name="assigneeId"]');
		assert.notOk(!!assigneeField, 'Assignee autocomplete field is not rendered for approval activity');
	});

	test('it does not show human display id or redirect icon for approval activity', async function (assert) {
		assert.expect(3);

		await renderComponent({
			_this: this,
			traits: ['withApprovalData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.equal(DetailsSection.typeValue, this.intl.t('fs.journeys.journey_requests.activity_type.approval'), 'Approval type is displayed');
		assert.notOk(DetailsSection.isRedirectIconVisible, 'Redirect icon is not shown for approval activity');
		const displayIdEl = document.querySelector('[data-test-id="activity-display-id"]');
		assert.notOk(!!displayIdEl, 'Human display id is not shown for approval activity');
	});

	test('it renders the basic details of form task activity which is not initiated', async function (assert) {
		assert.expect(13);

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated,
				due_date: null,
				is_mandatory: false
			}
		});

		assert.equal(DetailsSection.assignedToLabel, this.intl.t('fs.journeys.journey_requests.activities.assigned_to'), "Assigned to label is correct");

		assert.equal(DetailsSection.emptyAssignedToValue, "-", "Assignee is absent as expected");

		assert.equal(DetailsSection.dueDateFieldLabel, this.intl.t('fs.journeys.journey_requests.activities.due_date'), "Due date label is correct");

		assert.equal(DetailsSection.dueDateFieldValue, "", "Due date is absent as expected");

		assert.equal(DetailsSection.statusValue, this.activity.statusLabel, "'To be initiated' status is displayed");

		assert.ok(DetailsSection.isTypeIconVisible, 'Activity type icon is present');

		assert.equal(DetailsSection.typeValue, this.activity.typeIconLabelInfo.label, "'Form' activity type is displayed");

		assert.notOk(DetailsSection.isMandatoryChecked, "Mandatory checkbox is unchecked");

		assert.ok(DetailsSection.isTypeIconCardVisible, 'Activity type icon is present in activity card');

		assert.equal(DetailsSection.pendingActivityTitle, this.activity.data.title, 'Activity title is present as plain text');

		assert.notOk(DetailsSection.isActivityTitleRedirectable, 'Activity title with redirect option is absent if activity is not initiated');

		assert.equal(DetailsSection.cardAssignedToLabel, `${this.intl.t('fs.journeys.journey_requests.activities.assigned_to')}:`, 'Assigned to label is as expected in activity card');

		assert.equal(DetailsSection.cardAssignedToValue, '--', 'Activity assignee is absent for to be initiated form task type activity');
	});

	test('it renders the basic details of form task activity which is not initiated and has assignee and due date', async function (assert) {
		assert.expect(4);

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.to_be_initiated
			}
		});

		assert.notOk(DetailsSection.isAssignedToDisabled, 'Assignee is enabled for form task if user has edit privilege');

		assert.equal(DetailsSection.assignedToValue, this.activity.assigneeId.value, "Assignee name is present as expected");

		const formattedDueDate = this.moment.moment(this.activity.dueDate).format(helpdeskDateFormats[this.currentAccount.dateFormat]);
		assert.equal(DetailsSection.dueDateFieldValue, formattedDueDate, "Due date field value is as expected");

		assert.equal(DetailsSection.cardAssignedToValue, this.activity.data.assignee.name, 'Activity assignee name is displayed for to be initiated form task type activity which has assignee');
	});

	test('it renders the basic details of a form task activity which is initiated', async function (assert) {
		assert.expect(7);

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		assert.notOk(DetailsSection.isAssignedToDisabled, 'Assignee is enabled for form task if user has edit privilege');

		assert.equal(DetailsSection.assignedToValue, this.activity.assigneeId.value, "Assignee name is present as expected");

		const formattedDueDate = this.moment.moment(this.activity.dueDate).format(helpdeskDateFormats[this.currentAccount.dateFormat]);
		assert.equal(DetailsSection.dueDateFieldValue, formattedDueDate, "Due date field value is as expected");

		assert.notOk(DetailsSection.isPendingActivityTitle, 'Activity title is not present as plain text without redirection');

		assert.equal(DetailsSection.activityTitleWithRedirect, this.activity.data.title, 'Activity title with redirect option is as expected if activity is initiated');

		assert.notOk(DetailsSection.isActivityRedirectionDisabled, 'Form task activity redirection is enabled');

		assert.equal(DetailsSection.cardAssignedToValue, this.activity.data.assignee.name, 'Activity assignee name is displayed for initiated form task type activity which has assignee');
	});

	test("it renders the basic details of a form task activity which is initiated but doesn't have assignee or due date", async function (assert) {
		assert.expect(3);

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				due_date: null
			}
		});

		assert.equal(DetailsSection.emptyAssignedToValue, "-", "Assignee is absent as expected");

		assert.equal(DetailsSection.dueDateFieldValue, "", "Due date is absent as expected");

		assert.equal(DetailsSection.cardAssignedToValue, "--", 'Assigned to value is empty as there is no user assigned');
	});

	test("it renders the in progress form task activity in disabled state if user does't have edit privilege", async function (assert) {
		assert.expect(4);

		this.journeyRequestService.initializePrivileges([]);
		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
			}
		});

		assert.ok(DetailsSection.isAssignedToDisabled, "Assigned To field is disabled for form task if user doesn't have edit privilege");

		assert.equal(DetailsSection.assignedToValue, this.activity.assigneeId.value, "Assignee name is present as expected");

		const formattedDueDate = this.moment.moment(this.activity.dueDate).format(helpdeskDateFormats[this.currentAccount.dateFormat]);
		assert.equal(DetailsSection.dueDateFieldValue, formattedDueDate, "Due date field value is as expected");

		assert.ok(DetailsSection.isDueDateFieldDisabled, "Due date field is disabled for form task if user doesn't have edit privilege");
	});

	test('it should update the assignee of form activity', async function (assert) {
		assert.expect(3);

		const successFlashSpy = spyFlashMessage('success');

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress,
				due_date: '2025-01-27T00:00:00+05:30'
			}
		});

		assert.ok(DetailsSection.isUpdateBtnDisabled, 'Update button is disabled if no data is updated');

		await FormFields.autocompleteSelectMultiple('assigneeId', 'support', 0);
		assert.notOk(DetailsSection.isUpdateBtnDisabled, 'Update button is enabled if any data is updated');
		await DetailsSection.clickUpdateBtn();

		assert.ok(successFlashSpy.calledOnce, 'Journey request activity update success toaster message is displayed');
	});

	test('it should display error toaster if journey request activity update API throws 5XX error', async function (assert) {
		const errorFlashSpy = spyFlashMessage('danger'); 

		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});

		await FormFields.autocompleteSelectMultiple('assigneeId', 'support', 0);
		this.server.patch('/api/_/journeys/requests/:reqId/activities/:activityId', {}, 500);
		await DetailsSection.clickUpdateBtn();

		assert.ok(errorFlashSpy.calledOnce, 'Journey request activity update error toaster message is displayed');
	});

	test('it should display manual override confirmation modal if manual override is required', async function (assert) {
		assert.expect(5);
		const successFlashSpy = spyFlashMessage('success');
		
		this.server.isManualOverrideRequired = true;
		
		await renderComponent({
			_this: this,
			traits: ['withFormTaskData'],
			includeAssignee: true,
			options: {
				status: JOURNEY_ENTITY_STATUS_MAP.in_progress
			}
		});
		await FormUtils.autocompleteSelectMultiple('assigneeId', 'Aaron', 0);

		await click('[data-test-id="activity-update-btn"]');

		assert.ok(DetailsSection.isManualOverrideConfirmationModalVisible, 'Manual override confirmation modal is displayed');
		assert.ok('[data-test-id="confirmation-side-modal-content"]', 'Confirmation side modal content is present');
		await click('[data-test-id="cancel-confirmation-cancel"]');
		assert.notOk(DetailsSection.isManualOverrideConfirmationModalVisible, 'Manual override confirmation modal is not displayed');

		await click('[data-test-id="activity-update-btn"]');
		this.server.isManualOverrideRequired = false;
		await click('[data-test-id="cancel-confirmation-submit"]');
		assert.ok(successFlashSpy.calledOnce, 'Journey request activity update success toaster message is displayed');
		assert.notOk(DetailsSection.isManualOverrideConfirmationModalVisible, 'Manual override confirmation modal is not displayed');
	});
});
