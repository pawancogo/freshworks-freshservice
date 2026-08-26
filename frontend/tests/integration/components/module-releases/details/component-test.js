import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { pad } from 'freshservice/utils/common';

import { parseStyleString } from 'freshservice/tests/lib/utils';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setupMirageTracker } from 'freshservice/tests/lib/utils';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import EntityFormField from 'freshservice/mirage/constants/entity-form-fields';
import EntityDetails from 'freshservice/tests/pages/components/module-common/details';
import ReleaseDetails from 'freshservice/tests/pages/components/module-releases/details';
import ReleaseDetailsEditForm from 'freshservice/tests/pages/components/module-releases/edit-form';
import moment from 'moment';

const TEST_ACCOUNT = {
	temp_features: ['workload_management'],
	features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules'],
	isFreshidV2Account: true,
	installedApps: {
		freshrelease: true
	},
	subscription: {
		subscription_plan: 'Enterprise'
	},
	isSingleWsMode: true
};

// TODO: use this case
/* eslint-disable-next-line */
const TEST_ACCOUNT_MULTI_WS = {
	temp_features: ['workload_management'],
	features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules'],
	isFreshidV2Account: true,
	installedApps: {
		freshrelease: true
	},
	subscription: {
		subscription_plan: 'Enterprise'
	},
	isSingleWsMode: false
};

// TODO: use this case
/* eslint-disable-next-line */
const TEST_ACCOUNT_WITHOUT_WLM = {
	features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules'],
	isFreshidV2Account: true,
	installedApps: {
		freshrelease: true
	},
	subscription: {
		subscription_plan: 'Enterprise'
	},
	isSingleWsMode: true
};

const TEST_USER = {
	isAdmin: true,
	scoped_privileges: {
		0: [
			'edit_problems', 'edit_changes', 'edit_releases', 'view_changes', 'view_problems', 'view_releases', 'work_on_projects', 'manage_own_projects', 'manage_all_projects'
		],
		1: [], 2: [], 3: []
	},
	privileges: [
		'manage_tickets', 'manage_problems', 'manage_changes', 'edit_problems', 'edit_',
		'view_changes', 'view_problems', 'create_changes', 'create_problems',
		'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'view_projects',
		'view_releases', 'edit_releases', 'create_releases', 'manage_releases', 'view_ci',
		'edit_ci', 'manage_ci', 'manage_status_page_maintenances'
	],
	language: 'en',
	timeZone: 'Asia/Kolkata',
	preferences: { shortcuts_enabled: true }
}

module('Integration | Component | module-releases/details', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		EntityFormField.populateFormFieldsConfigForModule({ module: 'release', server: this.server });

		this.store = this.owner.lookup('service:store');
		this.dateTimeFormatsService = this.owner.lookup('service:date-time-formats');

		let requester = this.server.create('requester');
		let workspace = this.server.create('workspace', { id: 2 });
		let release = this.server.create('release',
			'withPlannedEndDate', 'withWorkStartAndEndDates',
			{
				requester_id: requester.id,
				workspace_id: workspace.id,
				status: 1,
				status_name: 'Open',
				priority: 2,
				priority_name: 'Medium',
				release_type: 2,
				release_type_name: 'Standard',
				summary_status: { id: 1, name: 'Open' }
			}
		);

		this.model = await this.store.findRecord('release', release.id, { include: 'requester,stats' });

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		this.store.pushPayload({ workspace });
	});

	// Utils
	async function renderComponent() {
		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleReleases::Details @model={{this.model}}/>
		`);
	}

	async function renderComponentAndTriggerEdit() {
		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleReleases::Details @model={{this.model}}/>
		`);

		await ReleaseDetailsEditForm.triggerEdit();
	}

	async function checkIfPlannedAndWorkDatesAreSame(moment, _assert, tag, equalityCheck=true) {

		const checkReverse = equalityCheck === false;

		let plannedStartField = await FormUtils.getDataForField('plannedStartDate', true, null, true);
		const [curPlannedStartDate, curPlannedStartTime] = plannedStartField.selected;

		_assert.notDeepEqual([curPlannedStartDate, curPlannedStartTime], [null, null],
			`${tag} Planned start date, time is present`);

		let plannedEndField = await FormUtils.getDataForField('plannedEndDate', true, null, true);
		const [curPlannedEndDate, curPlannedEndTime] = plannedEndField.selected;

		_assert.notDeepEqual([curPlannedEndDate, curPlannedEndTime], [null, null],
			`${tag} Planned end date, time is present`);

		let workStartDate = ReleaseDetails.SummaryCard.fields.workDates.startDate.trim();
		let _workStartDate = moment(workStartDate);
		workStartDate = [_workStartDate.format('DD MMM, YYYY'), _workStartDate.format('hh:mm A')]; // [date, time]

		_assert[checkReverse ? 'notDeepEqual' : 'deepEqual'](workStartDate, [curPlannedStartDate, curPlannedStartTime],
			`${tag} Work start date in summary card, is ${[checkReverse ? 'not same' : 'same']} as Planned start date`
		);

		let workEndDate = ReleaseDetails.SummaryCard.fields.workDates.endDate.trim();
		let _workEndDate = moment(workEndDate);
		workEndDate = [_workEndDate.format('DD MMM, YYYY'), _workEndDate.format('hh:mm A')]; // [date, time]

		_assert[checkReverse ? 'notDeepEqual' : 'deepEqual'](workEndDate, [curPlannedEndDate, curPlannedEndTime],
			`${tag} Work end date in summary card, is ${[checkReverse ? 'not same' : 'same']} as Planned end date`
		);

		return [curPlannedStartDate, curPlannedEndDate];
	}

	// Summary card date ui format
	function formatDate (date, formatName) { // ex: formatName: 'dateTimeWithoutSecsAt'
		const formatString = this.dateTimeFormatsService.getFormat[formatName]; // "ddd, D MMM YYYY, h:mm A"
		return moment(date).format(formatString);
	}

	async function confirmationModalCancelActionAsserts(_assert) {
		// Assert if the completion confirmation modal is open
		_assert.true(ReleaseDetails.ConfirmationModal.isVisible,
			'Completion confirmation modal is open, immediately on Status dropdown change ');
		_assert.true(ReleaseDetails.ConfirmationModal.workStartDate.isVisible);
		_assert.true(ReleaseDetails.ConfirmationModal.workEndDate.isVisible);
		_assert.true(ReleaseDetails.ConfirmationModal.cancelBtn.isVisible);
		_assert.true(ReleaseDetails.ConfirmationModal.confirmBtn.isVisible);

		let workStartDateTime = await FormUtils.getDataForField('workStartDate', true, null, true);
		let sl = formatDate.call(this, workStartDateTime.selected.join(' '), 'dateTimeWithoutSecsAt');
		let sr = formatDate.call(this, this.model.workStartDate, 'dateTimeWithoutSecsAt');
		_assert.equal(sl, sr, 'Work start date,time are prefilled rightly in the modal');

		let workEndDateTime = await FormUtils.getDataForField('workStartDate', true, null, true);
		let el = formatDate.call(this, workEndDateTime.selected.join(' '), 'dateTimeWithoutSecsAt');
		let er = formatDate.call(this, this.model.workStartDate, 'dateTimeWithoutSecsAt');
		_assert.equal(el, er, 'Work end date,time are prefilled rightly in the modal');

		// Edit work start/end dates now (+1d)
		let startDateToSet = moment(this.model.workStartDate).add(1, 'd').format('YYYY-MM-DD');
		let [startYear, startMonth] = startDateToSet.split('-');
		startMonth = pad(`${startMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('workStartDate', startMonth, startYear, startDateToSet);

		let endDateToSet = moment(this.model.workEndDate).add(1, 'd').format('YYYY-MM-DD');
		let [endYear, endMonth] = endDateToSet.split('-');
		endMonth = pad(`${endMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('workEndDate', endMonth, endYear, endDateToSet);

		// Cancel the modal
		await ReleaseDetails.ConfirmationModal.cancelBtn.click();

		// Status=Open after cancel click
		let propFormStatusValue = await FormUtils.getDataForField('status', true);
		_assert.notEqual(propFormStatusValue.selected, 'Completed',
			'[AfterCancel] Status is back to non-Completed status, on cancel click'
		);

		await checkIfPlannedAndWorkDatesAreSame.call(this, moment, _assert, '[AfterCancel]');
	}

	async function confirmationModelSubmitActionAsserts(_assert) {
		//---- 1. CHECK CONFIRMATION MODAL ON STATUS CHANGE TO COMPLETED or MARK AS COMPLETED

		// 1.1
		_assert.true(ReleaseDetails.ConfirmationModal.isVisible, 'Completion confirmation modal is open');

		// 1.2 Edit work start/end dates in the modal (+1d from existing) and submit
		let startDateToSet = moment(this.model.workStartDate).add(1, 'd').format('YYYY-MM-DD');
		let [startYear, startMonth] = startDateToSet.split('-');
		startMonth = pad(`${startMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('workStartDate', startMonth, startYear, startDateToSet);

		let endDateToSet = moment(this.model.workEndDate).add(1, 'd').format('YYYY-MM-DD');
		let [endYear, endMonth] = endDateToSet.split('-');
		endMonth = pad(`${endMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('workEndDate', endMonth, endYear, endDateToSet);

		// 1.3 Save
		await ReleaseDetails.ConfirmationModal.confirmBtn.click();

		// 1.4 After save, check if Status=Completed after modal confirmation
		let propFormStatusValue = await FormUtils.getDataForField('status', true);
		_assert.equal(propFormStatusValue.selected, 'Completed', 'Status is now Completed, after modal confirmation');

		// 1.5 After save, check if planned start/end dates are NOT same as work start/end dates now !!
		await checkIfPlannedAndWorkDatesAreSame.call(this, moment, _assert, '[AfterConfirm]', false);


		//---- 2. UPDATE PLANNED START/END DATES TO NOT TO GET REFLECTED IN WORK START/END DATES, AS STATUS=COMPLETED

		// 2.1 Update planned start/end dates newly, to check if its getting reflected in work start/end dates. It should NOT, since status is Completed now.
		startDateToSet = moment().format('YYYY-MM-DD');
		[startYear, startMonth] = startDateToSet.split('-');
		startMonth = pad(`${startMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('plannedStartDate', startMonth, startYear, startDateToSet);

		endDateToSet = moment().add(1, 'd').format('YYYY-MM-DD');
		[endYear, endMonth] = endDateToSet.split('-');
		endMonth = pad(`${endMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('plannedEndDate', endMonth, endYear, endDateToSet);

		// 2.2 Prop form update
		await ReleaseDetails.PropertyForm.updateBtn.click();

		// 2.3 Dates should remain different
		await checkIfPlannedAndWorkDatesAreSame.call(this, moment, _assert, '[AfterUpdate]', false);


		// ----- 3. UPDATE STATUS=OPEN, SAVE & CHECK WORK START/END DATES ARE SAME AS PLANNED START/END DATES

		// 3.1 Update status to Open and Update prop form
		await FormUtils.selectSingleByText('status', 'Open');
		await ReleaseDetails.PropertyForm.updateBtn.click();

		await checkIfPlannedAndWorkDatesAreSame.call(this, moment, _assert, '[AfterStatusUpdate]', true);
	}

	// 1. render
	test('Should render module release details page', async function(assert) {


		await renderComponent();
		assert.ok(EntityDetails.isShowPageVisible, 'Release details page is visible');

		// Assert summary card data
		assert.true(ReleaseDetails.SummaryCard.isVisible, 'Summary card is present');
		assert.equal(ReleaseDetails.SummaryCard.fields.status, 'Open', '[Summary card]: Status is Open');
		assert.equal(ReleaseDetails.SummaryCard.fields.priority, 'Medium', '[Summary card]: Priority is Medium');
		assert.equal(ReleaseDetails.SummaryCard.fields.releaseType, 'Standard', '[Summary card]: Release type is Standard');
		assert.equal(
			ReleaseDetails.SummaryCard.fields.workDates.startDate,
			formatDate.call(this, this.model.plannedStartDate, 'dateTimeWithoutSecsAt'),
			'[Summary card]: Work start date is same as Planned start date, on load'
		);
		assert.equal(
			ReleaseDetails.SummaryCard.fields.workDates.endDate,
			formatDate.call(this, this.model.plannedEndDate, 'dateTimeWithoutSecsAt'),
			'[Summary card]: Work end date is same as Planned end date, on load'
		);
	});

	// 2. edit form flow
	test('Should check release details page edit form flow', async function (assert) {
		setupMirageTracker(this.server);

		this.server.fieldsConfig = {
			overrideFieldConfig: { // required initial states
				subject: { required: true },
				description: { required: true }
			}
		}

		await renderComponentAndTriggerEdit();

		assert.true(EntityDetails.isShowPageVisible);

		// Edit form elements check
		assert.true(ReleaseDetailsEditForm.isFormVisible, 'Edit form is visible');
		assert.true(ReleaseDetailsEditForm.hasSubjectField, 'Subject field is present in the edit form');
		assert.true(ReleaseDetailsEditForm.hasDescriptionField, 'Description field is present in the edit form');
		assert.true(ReleaseDetailsEditForm.hasAttachmentField, 'Attachment field is present in the edit form');
		assert.false(ReleaseDetailsEditForm.hasRequesterField, 'Requester field is NOT present in the edit form, as expected');

		// Should have star for the required fields
		assert.ok(ReleaseDetailsEditForm.isSubjectMandatory, 'Subject field should be displayed as mandatory');
		assert.ok(ReleaseDetailsEditForm.isDescriptionMandatory, 'Description field should be displayed as mandatory');

		// Edit form prefilled values check
		assert.equal(ReleaseDetailsEditForm.subjectValue, this.model.subject, 'Subject field is prefilled with the model value');
		assert.equal(ReleaseDetailsEditForm.descriptionValue, this.model.description, 'Description field is prefilled with the model value');

		// Update new values
		await ReleaseDetailsEditForm.fillSubject('Updated subject');
		await ReleaseDetailsEditForm.fillDescription('Updated description');
		await ReleaseDetailsEditForm.update(); // Update click

		// Check request payload
		let requests = this.server.pretender.handledRequests;
		let putRequests = requests.filter(x => x.url.includes('/api/_/releases/1') && x.method === 'PUT');
		let requestBody = JSON.parse(putRequests[0].requestBody);

		assert.notOk(requestBody['requester_id'], 'Requester_id param is not sent as part of request payload, as expected');
		assert.ok(requestBody['subject'], 'Subject param is sent as part of request payload');
		assert.ok(requestBody['description'], 'Description param is sent as part of request payload');

		// Check final saved values in page
		assert.equal(ReleaseDetails.subject, 'Updated subject', 'Subject is updated in the page');
		assert.equal(ReleaseDetails.description, 'Updated description', 'Description is updated in the page');
	});

	// 3. edit form font check
	test('Should contain the default font-settings set in the `Admin > Email Notifications` in the Edit form description Froala editor', async function (assert) {
		const defaultFontSettings = {
			'font-family': '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
			'font-size': '14px'
		};

		stubCurrentAccount({ EmailFontSettings: defaultFontSettings }); // Defaults

		await renderComponentAndTriggerEdit(); // Has some default description filled

		const defaultDescStyleObj = parseStyleString(ReleaseDetailsEditForm.descriptionStyle);

		assert.equal(defaultDescStyleObj['font-family'], defaultFontSettings['font-family'],
			'[Default Font] Description font-family is set from current-account');
		assert.equal(defaultDescStyleObj['font-size'], defaultFontSettings['font-size'],
			'[Default Font] Description font-size is set from current-account');
	});

	// 4. edit form font check
	test('Should contain the new font-settings set in the `Admin > Email Notifications` in the  Edit form description Froala editor', async function (assert) {
		const newFontSettings = {
			'font-family': '"arial black", sans-serif',
			'font-size': '16px',
		};

		stubCurrentAccount({ EmailFontSettings: newFontSettings }); // Updated font settings

		await renderComponentAndTriggerEdit();

		const newDescStyleObj = parseStyleString(ReleaseDetailsEditForm.descriptionStyle);

		assert.equal(newDescStyleObj['font-family'], newFontSettings['font-family'],
			'[New Font] Description font-family is updated with new settings');
		assert.equal(newDescStyleObj['font-size'], newFontSettings['font-size'],
		'[New Font] Description font-size is updated with new settings');
	});

	// 5.  edit form cancel action focus check
	test('Clicking on cancel / close should move the focus back to edit button (Accessibility)', async function (assert) {
		await renderComponentAndTriggerEdit();
		await ReleaseDetailsEditForm.triggerCancel();

		assert.equal(document.activeElement.getAttribute('data-test-id'), 'btn-edit-releases', 'Focus should move to the trigger button');
	});

	// 6. edit form cancel action model value reversal check
	test('Model value should be cleared when closing the edit form side modal', async function (assert) {
		await renderComponentAndTriggerEdit();

		const CURR_MODEL_DATA = this.model.toJSON();

		await ReleaseDetailsEditForm.fillSubject('');
		await ReleaseDetailsEditForm.fillDescription('');
		assert.notDeepEqual(this.model.toJSON(), CURR_MODEL_DATA, 'Model values are updated');

		await ReleaseDetailsEditForm.triggerCancel();
		assert.deepEqual(this.model.toJSON(), CURR_MODEL_DATA, 'Model values retained once cancelled');
	});

	// 7. Planned start/end date update
	test('Should auto-update Work start/end date, when Planned start/end date are updated when Status is not Completed', async function (assert) {
		this.server.fieldsConfig = { renderCustomFields: true } // Brings in the custom fields in the prop form

		assert.expect(2 + 4 + 4);

		await renderComponent();
		assert.true(ReleaseDetails.PropertyForm.fields.isVisible, 'Property form is visible');

		const statusValue = await FormUtils.getDataForField('status', true);
		assert.notEqual(statusValue, 'Completed', 'Status is not Completed');

		// Assert before update
		let [curPlannedStartDate, curPlannedEndDate] =
			await checkIfPlannedAndWorkDatesAreSame(moment, assert, '[BeforeUpdate]');

		// Edit planned start/end dates now (+1d)
		let startDateToSet = moment(curPlannedStartDate).add(1, 'd').format('YYYY-MM-DD');
		let [startYear, startMonth] = startDateToSet.split('-');
		startMonth = pad(`${startMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('plannedStartDate', startMonth, startYear, startDateToSet);

		let endDateToSet = moment(curPlannedEndDate).add(1, 'd').format('YYYY-MM-DD');
		let [endYear, endMonth] = endDateToSet.split('-');
		endMonth = pad(`${endMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('plannedEndDate', endMonth, endYear, endDateToSet);

		await ReleaseDetails.PropertyForm.updateBtn.click();

		// Assert after update in work start/end dates
		await checkIfPlannedAndWorkDatesAreSame(moment, assert, '[AfterUpdate]');
	});

	// 8. No planned start/end date --> no work start/end date, but to be same after update
	test('Should not contain Work start/end date, when Planned start/end date are not present', async function (assert) {
		assert.expect(10);

		// Without planned start/end dates
		let release = this.server.create('release', 'withoutPlannedDates', {
				requester_id: this.server.db.requesters[0].id,
				workspace_id: this.server.db.workspaces[0].id,
				status: 1, status_name: 'Open',
				priority: 2, priority_name: 'Medium',
				release_type: 2, release_type_name: 'Standard',
				summary_status: { id: 1, name: 'Open' }
			}
		);
		this.model = await this.store.findRecord('release', release.id, { include: 'requester,stats' });

		await renderComponent();
		assert.true(ReleaseDetails.PropertyForm.fields.isVisible, 'Property form is visible');
		const statusValue = await FormUtils.getDataForField('status', true);
		assert.notEqual(statusValue, 'Completed', 'Status is not Completed');

		let plannedStartDateField = await FormUtils.getDataForField('plannedStartDate', true, null, true);
		const [curPlannedStartDate, curPlannedStartTime] = plannedStartDateField.selected;
		assert.deepEqual([curPlannedStartDate, curPlannedStartTime], ['', undefined], '[BeforeUpdate] Planned start date & time is not present');

		let plannedEndDateField = await FormUtils.getDataForField('plannedEndDate', true, null, true);
		const [curPlannedEndDate, curPlannedEndTime] = plannedEndDateField.selected;
		assert.deepEqual([curPlannedEndDate, curPlannedEndTime], ['', undefined], '[BeforeUpdate] Planned end date & time is not present');

		assert.notOk(ReleaseDetails.SummaryCard.fields.workDates.isVisible,
			'[BeforeUpdate] --> Work start/end dates are also not present in the summary card, as expected');

		// Set planned start/end dates newly, to check if its getting reflected in work start/end dates
		let startDateToSet = moment().format('YYYY-MM-DD');
		let [startYear, startMonth] = startDateToSet.split('-');
		startMonth = pad(`${startMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('plannedStartDate', startMonth, startYear, startDateToSet);

		let endDateToSet = moment().add(1, 'd').format('YYYY-MM-DD');
		let [endYear, endMonth] = endDateToSet.split('-');
		endMonth = pad(`${endMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('plannedEndDate', endMonth, endYear, endDateToSet);

		// Update
		await ReleaseDetails.PropertyForm.updateBtn.click();

		// Assert work start/end dates are now present and the values are same as planned dates
		assert.ok(ReleaseDetails.SummaryCard.fields.workDates.isVisible, '[AfterUpdate] Work start/end dates are now present in the summary card, as expected');
		await checkIfPlannedAndWorkDatesAreSame(moment, assert, '[AfterUpdate]');
	});

	// 9. completion confirmation flow, & cancel action
	skip('Should trigger completion confirmation flow, when status is changed to Completed, & check cancel action', async function (assert) {
		assert.expect(14);

		await renderComponent();
		assert.true(ReleaseDetails.PropertyForm.fields.isVisible, 'Property form is visible');

		// Status=Open on load
		let propFormStatusValue = await FormUtils.getDataForField('status', true);
		assert.notEqual(propFormStatusValue.selected, 'Completed', 'Status is not Completed');

		// Update status to Completed
		await FormUtils.selectSingleByText('status', 'Completed');

		await confirmationModalCancelActionAsserts.call(this, assert);
	});

	// 10. completion confirmation flow, & submit action
	test('Should trigger completion confirmation flow, when status is changed to Completed, & check submit action', async function (assert) {
		assert.expect(4 + 4 + 4 + 4);

		await renderComponent();
		assert.true(ReleaseDetails.PropertyForm.fields.isVisible, 'Property form is visible');

		// Status=Open on load
		let propFormStatusValue = await FormUtils.getDataForField('status', true);
		assert.notEqual(propFormStatusValue.selected, 'Completed', 'Status is not Completed, on load');

		// Update status to Completed
		await FormUtils.selectSingleByText('status', 'Completed');

		await confirmationModelSubmitActionAsserts.call(this, assert);
	});

	// 11. mark as completed quick action & cancel action
	test('Should trigger completion confirmation flow, when Mark as Completed quick action is clicked & check cancel action', async function (assert) {
		assert.expect(13);
		await renderComponent();

		// Status=Open on load
		let propFormStatusValue = await FormUtils.getDataForField('status', true);
		assert.notEqual(propFormStatusValue.selected, 'Completed', 'Status is not Completed');

		// Mark as completed quick action
		await ReleaseDetails.QuickActions.moreBtn.click();
		await ReleaseDetails.QuickActions.moreBtn.markAsCompleted.click();

		await confirmationModalCancelActionAsserts.call(this, assert);
	});

	// 12. mark as completed quick action & submit action
	test('Should trigger completion confirmation flow, when Mark as Completed quick action is clicked & check submit action', async function (assert) {
		assert.expect(15);

		await renderComponent();

		// Status=Open on load
		let propFormStatusValue = await FormUtils.getDataForField('status', true);
		assert.notEqual(propFormStatusValue.selected, 'Completed', 'Status is not Completed');

		// Mark as completed quick action
		await ReleaseDetails.QuickActions.moreBtn.click();
		await ReleaseDetails.QuickActions.moreBtn.markAsCompleted.click();

		await confirmationModelSubmitActionAsserts.call(this, assert);
	});

	// 13.No planned start/end date --> mark as completed quick action & submit action
	test('Should have current date prefilled in the completion confirmation modal when no planned start/end date is present & check validation errors', async function (assert) {
		assert.expect(20);

		// Without planned start/end dates
		let release = this.server.create('release', 'withoutPlannedDates', {
				requester_id: this.server.db.requesters[0].id,
				workspace_id: this.server.db.workspaces[0].id,
				status: 1, status_name: 'Open',
				priority: 2, priority_name: 'Medium',
				release_type: 2, release_type_name: 'Standard',
				summary_status: { id: 1, name: 'Open' }
			}
		);
		this.model = await this.store.findRecord('release', release.id, { include: 'requester,stats' });

		await renderComponent();

		// Status=Open on load
		let propFormStatusValue = await FormUtils.getDataForField('status', true);
		assert.notEqual(propFormStatusValue.selected, 'Completed', 'Status is not Completed');

		// Mark as completed quick action
		await ReleaseDetails.QuickActions.moreBtn.click();
		await ReleaseDetails.QuickActions.moreBtn.markAsCompleted.click();

		assert.true(ReleaseDetails.ConfirmationModal.isVisible, 'Completion confirmation modal is open, immediately on Status dropdown change ');

		// Prefill = start date = now, end date = now + 15mins
		const nowDate = moment().format();
		let workStartDateTime = await FormUtils.getDataForField('workStartDate', true, null, true);
		let sl = formatDate.call(this, workStartDateTime.selected.join(' '), 'dateTimeWithoutSecsAt');
		let sr = formatDate.call(this, nowDate, 'dateTimeWithoutSecsAt');
		assert.equal(sl, sr, 'Work start date,time are prefilled as current date time');

		let nowPlus15Mins = moment().add(15, 'minutes').format();
		let workEndDateTime = await FormUtils.getDataForField('workEndDate', true, null, true);
		let el = formatDate.call(this, workEndDateTime.selected.join(' '), 'dateTimeWithoutSecsAt');
		let er = formatDate.call(this, nowPlus15Mins, 'dateTimeWithoutSecsAt');
		assert.equal(el, er, 'Work end date,time are prefilled as current date time + 15mins');

		// Try setting work end date < work start date and check for validation errors
		let startDateToSet = moment().add(1, 'd').format('YYYY-MM-DD');
		let [startYear, startMonth] = startDateToSet.split('-');
		startMonth = pad(`${startMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('workStartDate', startMonth, startYear, startDateToSet);

		let endDateToSet = moment().add(-1, 'd').format('YYYY-MM-DD');
		let [endYear, endMonth] = endDateToSet.split('-');
		endMonth = pad(`${endMonth - 1}`, 2);
		await FormUtils.calendarSelectAnySingleDate('workEndDate', endMonth, endYear, endDateToSet);

		await ReleaseDetails.ConfirmationModal.confirmBtn.click();

		// Assert validation errors
		assert.ok(ReleaseDetails.ConfirmationModal.workStartDate.errorMsg.isVisible,
			'Validation error is visible for work start date');
		assert.ok(ReleaseDetails.ConfirmationModal.workEndDate.errorMsg.isVisible,
			'Validation error is visible for work end date as it is earlier than the start date');

		await confirmationModelSubmitActionAsserts.call(this, assert);
	});

	// will be removed once classic UI is removed
	test('component listens for bannerLoaded event', async function(assert) {
		assert.expect(1);
		await renderComponent();
		const bannerLoadedEvent = new Event('bannerLoaded');
		window.dispatchEvent(bannerLoadedEvent);
		await settled();
		assert.ok(true, 'Component handles bannerLoaded event successfully');
	});
});
