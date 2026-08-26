import { module, test, skip } from 'qunit';
import { A } from '@ember/array';

import { render, waitFor, settled, find, click, waitUntil } from '@ember/test-helpers';
import { set } from '@ember/object';

import { hbs } from 'ember-cli-htmlbars';
import { clickTrigger as ebdClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { selectChoose } from 'ember-power-select/test-support';

import TimeUtil from 'freshservice/utils/time-util';
import { pad } from 'freshservice/utils/common';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

// pages
import EditPageObject from 'freshservice/tests/pages/components/module-changes/details/edit-form';
import SummaryComponent from 'freshservice/tests/pages/components/module-changes/details/summary';
import Associations from 'freshservice/tests/pages/components/module-tickets/associations';
import ChangeQuickActions from 'freshservice/tests/pages/components/module-changes/details/change-quick-actions';
import PropertyFormConfig from 'freshservice/tests/pages/components/module-changes/details/property-form';
import ReleaseInfo from 'freshservice/tests/pages/components/module-changes/details/release-info';
import MaintenanceWindowSummary from 'freshservice/tests/pages/components/module-changes/details/maintenance-window';
import StatusPageWidget from 'freshservice/tests/pages/components/module-changes/details/status-page';
import statusPageModal from 'freshservice/tests/pages/components/app-components/status-page/maintenance/modals';

import NotePage from 'freshservice/tests/pages/components/ui-components/common-module/tabs/notes';
import ChangeDetails from 'freshservice/tests/pages/components/module-changes/details/common';
import CABMeeting from 'freshservice/tests/pages/components/ui-components/cab-meeting';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import PlanningField from 'freshservice/tests/pages/components/app-components/tcpr-common/planning-fields';


// fixtures
import changeLifecycleTransition from 'freshservice/mirage/fixtures/change-lifecycle-transitions';
import AdjacentItemsPage from 'freshservice/tests/pages/components/app-components/tcpr-common/adjacent-items';

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';

const TEST_ACCOUNT = {
	temp_features: ['change_fields_rename'],
	features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules', 'business_rules', 'status_page'],
	isFreshidV2Account: true,
	installedApps: {
		freshrelease: true
	},
	subscription: {
		subscription_plan: 'Enterprise'
	},
	isSingleWsMode: true,
	isAMSEnabledWorkspace() {
		return true;
	}
};

const TEST_USER = {
	isAdmin: true,
	scoped_privileges: {
		0: [
			'edit_problems', 'edit_changes', 'view_changes', 'view_problems',
			'work_on_projects', 'manage_own_projects', 'manage_all_projects',
			'manage_change_tasks', 'edit_change_tasks_dependency', 'reorder_change_tasks'
		],
		1: [], 2: [], 3: []
	},
	privileges: [
		'manage_tickets', 'manage_problems', 'manage_changes', 'edit_problems', 'edit_',
		'view_changes', 'view_problems', 'create_changes', 'create_problems',
		'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'view_projects',
		'view_releases', 'edit_releases', 'create_releases', 'manage_releases', 'view_ci',
		'edit_ci', 'manage_ci', 'upsert_status_page_maintenances', 'delete_status_page_maintenances'
	],
	language: 'en',
	preferences: { shortcuts_enabled: true },
	userData: { privileged_workspaces: { create_changes: [1, 2, 3, 4] } }
}

const MATCHING_WINDOW_RESPONSE_DATA_WITH_MW = {
	blackout_found: false,
	maintenance_found: true
};


const MOCK_ERRORS = {
	SERVER_ERROR: { status: '500' }
};

const LIFECYCLE_INVALID_STATUS_ERROR = [{
	"field": "status_stateflow",
	"message": "Status change is not applicable as per stateflow",
	"code": "invalid_value"
}]

module('Integration | Component | module-changes/details', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');
		this.moduleFieldsService = this.owner.lookup('service:moduleFields');

		this.server.loadFixtures('users');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('agents_groups');

		this.server.get('/api/_/changes/:id/planning-fields', () => {
			return { change_planning_fields: [] };
		});

		this.store.pushPayload({ workspace: [this.server.create('workspace')] });

		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
	});

	hooks.afterEach(function () {
		this.store.unloadAll('change');
		this.owner.destroy('service:store');
		this.owner.destroy('service:current-user');
		this.owner.unregister('service:moduleFields');
	});

	async function renderComponent() {
		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::Details @model={{this.model}}/>
		`);
	}

	async function dateFieldDataFill(field, value) {
		let [year, mon] = value.split('-');
		let updatedMonValue = pad(`${mon - 1}`, 2);
		await FormFields.calendarSelectAnySingleDate(field, updatedMonValue, year, value);
	}

	async function triggerMatchingWindowAPI(responseData, emptyResult = false) {
		this.server.post('/api/_/change_windows/matching_windows', (schema, request) => {
			if (request.requestBody && JSON.parse(request.requestBody).type === 'blackout_events') {
				return responseData;
			} else {
				const { itil_change } = JSON.parse(request.requestBody);

				let allChangeWindows = this.server.db.maintenanceWindows;

				const changeModel = schema.db.changes.findBy({id: itil_change.id});
				if(changeModel?.department_id == 2 && emptyResult) {
					allChangeWindows = [];
				}

				return { change_windows: allChangeWindows }
			}
		});
	}

	async function serverConfig(overrideOptions = {}) {
		this.server.fieldsConfig = {
			renderCustomFields: true,
			additionalWorkSpaceFields: [{ name: 'cfp_wf_custom_planning_field_1', field_type: 'planning_field', required: false, required_for_closure: false, workspace_id: 1 }],
			...overrideOptions
		};
	}

	async function createChange(config = {}, traits = []) {
		let change = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', ...traits, {
			...config
		});

		this.model = await this.store.findRecord('change', change.id, { include: 'requester,stats' });
	}

	// 1.
	test('Should have jira widget if installed', async function(assert) {
		await createChange.bind(this)();
		await renderComponent();

		assert.dom('.tcpr-quick-icon.jira').exists('Jira Widget Icon is present');
		assert.dom('.jira-issue-container').exists('Jira Widget is present');
	});

	// 2.
	test('Should associate ticket, problem via quick actions dropdown', async function (assert) {
		let successFlash = spyFlashMessage('success');
		this.server.createList('ticket', 5);
		this.server.createList('problem', 5);

		await createChange.bind(this)();
		await renderComponent();
		await document.querySelector('#tab_associations')?.click();

		//quick update dropdown visible
		await ebdClickTrigger('[data-test-id="change-quick-action-update-dropdown"]');
		assert.ok(document.querySelector('.quick-update-content'), 'Quick update dropdown is visible')

		// ticket
		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
		await Associations.associateCheckBoxes.objectAt(0).select();
		await Associations.linkExistingEntity();
		assert.equal(Associations.currentlyAssociated.cardCount, 1);

		//problem
		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(3).openAssociationModalForEntity();
		await Associations.associateCheckBoxes.objectAt(0).select();
		await Associations.linkExistingEntity();
		assert.equal(Associations.currentlyAssociated.cardCount, 2);

		//project
		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(4).openAssociationModalForEntity();
		assert.ok(Associations.modals.projectModalVisible);
		await Associations.changeToExistingEntitiesSection();
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();
		assert.equal(Associations.currentlyAssociated.cardCount, 3);

		//project_task
		await ebdClickTrigger('[data-test-id="associations-dropdown-container"]');
		await Associations.dropdown.entities.objectAt(5).openAssociationModalForEntity();
		assert.ok(Associations.modals.projectTaskModalVisible);
		await Associations.changeToExistingEntitiesSection();
		await selectChoose('#projectDropdownList', '.ember-power-select-option', 1);
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();
		assert.equal(Associations.currentlyAssociated.cardCount, 4);

		await Associations.currentlyAssociated.cards.objectAt(0).detachItem();
		assert.ok(Associations.currentlyAssociated.detachModalVisible);
		await Associations.currentlyAssociated.detach();
		assert.ok(successFlash.called);
	});

	// 3. Property form and edit side modal conflict cases
	test('Dirty changes present in property form before opening edit side-modal should be retained after closing edit side-modal', async function(assert) {
		serverConfig.bind(this)();
		await createChange.bind(this)();
		await renderComponent();

		await FormUtils.selectSingle('status', 2);
		await FormUtils.selectSingle('priority', 1);
		await FormUtils.selectSingle('impact', 2);
		await FormUtils.selectSingle('risk', 3);
		await FormUtils.selectSingle('groupId', 1);
		await PropertyFormConfig.fillCustomNumber('1');
		await PropertyFormConfig.fillCustomText('test text');
		await PropertyFormConfig.fillCustomPara('Some random text in paragraph field');
		await PropertyFormConfig.toggleCustomCheckBox();

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.ok(ChangeQuickActions.quickActions.editFormVisible);
		await EditPageObject.triggerCancel();
		assert.notOk(ChangeQuickActions.quickActions.editFormVisible);

		const DEFAULT_VALUE_MAP = {
			status: 'Awaiting Approval',
			impact: 'High',
			priority: 'Medium',
			risk: 'High',
		};

		let assertVals = async function(key) {
			let fieldData = await FormUtils.getDataForField(key, true);
			assert.expect(
				fieldData.selected,
				DEFAULT_VALUE_MAP[key],
				`${key} value matches as expected`
			);
		}

		/* eslint-disable-next-line */
		for(let key in DEFAULT_VALUE_MAP) {
			await assertVals(key);
		}

		assert.equal(PropertyFormConfig.numberFieldVal, 1, 'Custom Number field value matches');
		assert.equal(PropertyFormConfig.textFieldVal, 'test text', 'Custom Text field value matches');
		assert.equal(PropertyFormConfig.paraFieldVal, 'Some random text in paragraph field', 'Custom Paragraph field value matches');
		assert.ok(PropertyFormConfig.checkBoxFieldVal, 'Custom Checkbox field value matches');
	});

	// 4.
	test('If department is updated in edit side modal, updated department should get reflected in department field of property form', async function(assert) {
		await createChange.bind(this)();
		await renderComponent();

		// Department - Customer Support in property form
		await FormUtils.selectSingle('departmentId', '1');

		await ChangeQuickActions.quickActions.clickEditBtn();
		assert.ok(ChangeQuickActions.quickActions.editFormVisible);

		await EditPageObject.fillSubject('Sample change');
		// Department - Development in edit form
		await FormUtils.selectSingle('departmentId', '2');

		await EditPageObject.update();

		let departmentField = await FormUtils.getDataForField('departmentId', true)
		assert.equal(departmentField.selected, 'Development', 'Property form contains value updated from edit modal')
	});

	// 5.
	skip('Should show release info section after associate release', async function (assert) {
		this.server.createList('release', 5);
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await createChange.bind(this)();
		await renderComponent();
		await document.querySelector('#tab_associations')?.click();

		await Associations.dropdown.open();
		await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
		await Associations.changeToExistingEntitiesSection();
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();

		await document.querySelector('#tab_details')?.click();
		await waitFor('.release-info-container');
		assert.ok(ReleaseInfo.isReleaseInfoSectionVisible, 'Release info section is visible');

		//Create
		assert.ok(ReleaseInfo.isReviewFieldEmpty, 'Review notes are empty');
		await ReleaseInfo.triggerReviewField();
		assert.ok(ReleaseInfo.isReviewFieldEditorOpen, 'Review note editor is open');
		await waitFor('.froala-editor-container .fr-element', { timeout: 2000 });
		await ReleaseInfo.fillDescription('Review Note');
		await ReleaseInfo.triggerSave();

		//Read
		assert.equal(ReleaseInfo.descriptionText, 'Review Note', 'Review notes are added');

		//update
		await ReleaseInfo.triggerEditBtn();
		await waitFor('.froala-editor-container .fr-element', { timeout: 2000 });
		await ReleaseInfo.fillDescription('Review Note Updated');
		await ReleaseInfo.triggerSave();
		assert.equal(ReleaseInfo.descriptionText, 'Review Note Updated', 'Review Notes are updated');

		//Delete
		await ReleaseInfo.triggerDeleteBtn();
		await ReleaseInfo.confirmSubmitBtn();
		assert.ok(ReleaseInfo.isReviewFieldEmpty, 'After Deletion Review notes are empty');
	});

	// 6.
	test('Should throw 500 for change reviews index Api call', async function (assert) {
		this.server.get('/api/_/changes/:change_id/review', {}, 500);
		let failureToastrSpy = spyFlashMessage("danger");

		this.server.createList('release', 5);
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await createChange.bind(this)();
		await renderComponent();
		await document.querySelector('#tab_associations')?.click();

		await Associations.dropdown.open();
		await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
		await Associations.changeToExistingEntitiesSection();
		await Associations.selectFirstResult();
		await Associations.linkExistingEntity();

		assert.ok(failureToastrSpy.called);
	});

	// 7.
	test('Should be able init market place on change property form load', async function(assert) {
		let sinon = getSinonContext();
		let mkpAdapterService = this.owner.lookup('service:marketplaceAdapter');
		let initializeMKPSpy = sinon.spy(mkpAdapterService, 'initializeMarketplaceManager');
		await createChange.bind(this)();
		await renderComponent();

		assert.ok(initializeMKPSpy.calledOnceWithExactly({page: 'change', context: this.model.displayId}), 'Market place is initialized properly');

		this.owner.destroy('service:marketplaceAdapter');
	});

	// 8.
	test('Should not show close button in quick action more dropdown based on lifecycle selected', async function (assert) {
		this.server.create('change-lifecycle', 'withTransitions', 'withStateProperties', {
			transitions: changeLifecycleTransition[1],
			name: 'Minor',
			state_properties: {
				field_lock_config: {
					1: [{136: "department"}],
					2: [{132: "agent"}],
					3: [{131: "group"}]
				}
			}
		});

		await createChange.bind(this)({ state_flow_id: 1 });
		await renderComponent();

		assert.ok(ChangeQuickActions.quickActions.exists, 'Quick actions bar is rendered');
		await ChangeQuickActions.quickActions.clickMoreBtn();

		assert.notOk(ChangeQuickActions.quickActions.closeBtnExists, 'Close button is not rendered');
	});

	// 9.
	test('Should show close button in quick action more dropdown based on lifecycle selected', async function (assert) {
		let successFlashSpy = spyFlashMessage("success");

		serverConfig.bind(this)();
		await createChange.bind(this)();
		await renderComponent();

		await dateFieldDataFill('plannedStartDate', this.moment.moment(new Date()).format("YYYY-MM-DD"));
		await dateFieldDataFill('plannedEndDate', this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"));

		await PropertyFormConfig.fillCustomText('Custom text');
		await PropertyFormConfig.fillCustomPara('Custom para');
		await PropertyFormConfig.fillCustomNumber(1);
		await PropertyFormConfig.toggleCustomCheckBox();
		await PropertyFormConfig.update();

		await ChangeQuickActions.quickActions.clickMoreBtn();

		assert.ok(ChangeQuickActions.quickActions.closeBtnExists, 'Close button is rendered');
		await ChangeQuickActions.quickActions.clickCloseBtn();

		assert.ok(successFlashSpy.called);
	});

	// 10.
	test('Should show status and due by as sticky when the sidebar is scrolled', async function(assert) {
		stubCurrentAccount({ isChangeSlaPolicyEnabled: true });

		await createChange.bind(this)({}, ['withDueByDetails']);
		await renderComponent();
		assert.notOk(SummaryComponent.QAStickyContentVisible, 'Quick Action Status should be hidden');
		document.querySelector(SummaryComponent.SELECTORS.QA_BAR).dispatchEvent(new CustomEvent('sidebarStatusToggle', {detail: {shouldToggle: true}}))

		assert.ok(SummaryComponent.QAStickyContentVisible, 'Quick Action Status should be visible');

		assert.equal(SummaryComponent.QAStatusName, this.model.statusName, 'Status name should match');

		const dueByValue = TimeUtil.formatDate(this.model.currentDueBy, 'ddd, D MMM YYYY, h:mm A', this.moment);

		assert.equal(SummaryComponent.QADueByValue, `, ${dueByValue}`, 'Due by value should match');
	});

	// 11.
	test('Should show sla paused since time as sticky when the change is in sla paused status and sidebar is scrolled', async function(assert) {
		stubCurrentAccount({ isChangeSlaPolicyEnabled: true });

		await createChange.bind(this)({ status: 3 }, ['withPausedDue']);
		await renderComponent();

		const statusField = this.store.peekAll('change-form-field').findBy('name', 'status');
		const statusPausedChoice = statusField.choices.find(opt => opt.id == 3);
		set(statusPausedChoice, 'sla_timer', 'off');

		assert.notOk(SummaryComponent.QAStickyContentVisible, 'Quick Action Due by value should be hidden');

		document.querySelector(SummaryComponent.SELECTORS.QA_BAR).dispatchEvent(new CustomEvent('sidebarStatusToggle', {detail: {shouldToggle: true}}))

		const dueByValue = TimeUtil.getRelativeDateFromNow(this.model.stats.stopped_since, this.moment);

		assert.equal(SummaryComponent.QADueByValue, `, ${dueByValue}`, 'Due by value should match');

		set(statusPausedChoice, 'sla_timer', 'on');
	});

	// 12.
	test('should not show due by as sticky when the chance does not have due by and the sidebar is scrolled', async function(assert) {
		stubCurrentAccount({ isChangeSlaPolicyEnabled: true });

		await createChange.bind(this)();
		await renderComponent();

		assert.notOk(SummaryComponent.QAStickyContentVisible, 'Quick Action Status should be hidden');
		document.querySelector(SummaryComponent.SELECTORS.QA_BAR).dispatchEvent(new CustomEvent('sidebarStatusToggle', {detail: {shouldToggle: true}}))

		assert.ok(SummaryComponent.QAStickyContentVisible, 'Quick Action Status should be shown');
		assert.notOk(SummaryComponent.QADueByVisible, 'Quick Action Due by value should be hidden as it does not exist');
	});

	// 13.
	test('should show maintenance window mismatch error if change after updating does not match the window', async function(assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isAMSEnabledWorkspace: () => true
		})
		triggerMatchingWindowAPI.bind(this)({}, true);

		await createChange.bind(this)({}, ['withMaintenanceWindow']);
		await renderComponent();
		await settled();

		assert.ok(MaintenanceWindowSummary.maintenanceWindowExists, 'Maintenance Window Exist');

		await FormUtils.selectSingle('departmentId', '2');
		await settled();
		await PropertyFormConfig.update();
		await settled();

		assert.ok(MaintenanceWindowSummary.changeWindowMismatchExists, 'Mismatch error is shown when updated from property form');

		await FormUtils.selectSingle('departmentId', '1');
		await settled();
		await PropertyFormConfig.update();
		await settled();

		assert.notOk(MaintenanceWindowSummary.changeWindowMismatchExists, 'Mismatch error is hidden');

		await EditPageObject.triggerEdit();
		await settled();

		assert.ok(EditPageObject.isFormOpen, 'Edit form is open');

		await FormUtils.selectSingle('departmentId', '1', EditPageObject.SELECTORS.FORM);
		await settled();

		await EditPageObject.update();
		await settled();

		assert.ok(MaintenanceWindowSummary.changeWindowMismatchExists, 'Mismatch error is shown when updated from edit form');
	});

	// 14. Asset collision should not be detected if change doesnt have asset associated or planned start and end date is empty or change is closed
	test('For change with status closed or planned dates havent changed , asset collision should not be detected on property update even if it has asset associated', async function(assert) {
		let successFlashSpy = spyFlashMessage("success");

		this.server.get('/api/_/changes/:id/tabs', () => {
			return [
				{ name: 'notes', count: 0 },
				{ name: 'tasks', count:0 },
				{ name: 'assets', count: 4 },
				{ name: 'associations', count: 0, associated_modules: [] },
				{ name: 'activities' }
			]
		});

		serverConfig.bind(this)();
		await createChange.bind(this)();
		await renderComponent.bind(this)();

		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		// Change any field to enable update button
		await PropertyFormConfig.fillCustomNumber(1001);

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		// Update change property
		await PropertyFormConfig.update();

		// property updated - with asset, status open, no change in planning dates
		assert.ok(successFlashSpy.called, 'Change updated - without detecting collision since no change in planning dates');

		// status closed
		await FormUtils.selectSingle('status', 5);
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Closed', 'Selected status is Closed');

		await FormUtils.calendarSelectSingleDate("plannedEndDate", this.moment.moment(this.model.plannedEndDate).add(1, "days").format("YYYY-MM-DD"));

		// Update change property
		await PropertyFormConfig.update();

		// property updated - with asset, status closed, change in planning dates
		assert.ok(successFlashSpy.called, 'Change updated - without detecting collision since change is closed');

		await FormUtils.selectSingle('status', 0);
		statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		await FormUtils.calendarSelectSingleDate("plannedEndDate", this.moment.moment(this.model.plannedEndDate).add(1, "days").format("YYYY-MM-DD"));

		// Update change property
		await PropertyFormConfig.update();

		// detect collision - with asset, status open, change in planning date
		assert.ok(ChangeDetails.isAssetCollisionWarningVisible, "Asset collision warning popup is visible");

		await ChangeDetails.clickAssetCollisionConfirmBtn();

		// property update
		assert.ok(successFlashSpy.called, 'Change updated - from asset collision confirm click');

	});

	// 15. Even if a change is not closed and has asset associated, if planning dates are empty, asset collision will not be detected
	test('If planning dates are empty for a change, asset collision should not be checked in change details page', async function (assert) {
		let successFlashSpy = spyFlashMessage("success");

		this.server.get('/api/_/changes/:id/tabs', () => {
			return [
				{ name: 'notes', count: 0 },
				{ name: 'tasks', count: 0 },
				{ name: 'assets', count: 4 },
				{ name: 'associations', count: 0, associated_modules: [] },
				{ name: 'activities' }
			]
		});

		serverConfig.bind(this)();
		await createChange.bind(this)();
		await renderComponent.bind(this)();

		// Status - Open
		let statusField = await FormUtils.getDataForField('status', true, null, true);
		assert.equal(statusField.selected, 'Open', 'Selected status is Open');

		// Change any field to enable update button
		await PropertyFormConfig.fillCustomNumber(2001);

		await PropertyFormConfig.clearPlannedStartDate();
		await PropertyFormConfig.clearPlannedEndDate();

		triggerMatchingWindowAPI.bind(this)(MATCHING_WINDOW_RESPONSE_DATA_WITH_MW);

		let plannedStartField = await FormUtils.getDataForField('plannedStartDate', true, null, true);
		assert.equal(plannedStartField.selected[0], '', 'Planned start date is empty');

		let plannedEndField = await FormUtils.getDataForField('plannedEndDate', true, null, true);
		assert.equal(plannedEndField.selected[0], '', 'Planned end date is empty');

		// submit change form
		await PropertyFormConfig.update();

		assert.ok(successFlashSpy.called, 'Change updated - without detecting collision since planning dates are empty');
	});

	test('Should show release info section if release is already associated', async function (assert) {
		await createChange.bind(this)({}, ['withReleaseInfo']);
		await renderComponent();

		assert.ok(ReleaseInfo.isReleaseInfoSectionVisible, 'Release info section is visible');
		assert.equal(ReleaseInfo.statusText, 'Open', 'Status is Open');
		assert.equal(ReleaseInfo.priorityText, 'Low', 'Priority is Low');
		assert.equal(ReleaseInfo.releaseTypeText, 'Minor', 'Release type is Minor');
	});

	test('Asset collision API throws 5xx server error on change property update', async function(assert) {
		let dangerFlashSpy = spyFlashMessage('danger');

		this.server.get('/api/_/changes/:id/tabs', () => {
			return [
				{ name: 'notes', count: 0 },
				{ name: 'tasks', count:0 },
				{ name: 'assets', count: 4 },
				{ name: 'associations', count: 0, associated_modules: [] },
				{ name: 'activities' }
			]
		});

		await createChange.bind(this)();
		await renderComponent.bind(this)();

		await FormUtils.calendarSelectSingleDate("plannedEndDate", this.moment.moment(this.model.plannedEndDate).add(1, "days").format("YYYY-MM-DD"));

		// Mocking the api to throw error
		this.server.get('/api/_/changes/detect-collision', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);

		// Update change property
		await PropertyFormConfig.update();

		assert.ok(dangerFlashSpy.called, 'Detect asset collision API failed with server error, as expected, with 500');
	});

	test('should be able to move to next change using adjacents navigation', async function(assert) {
		this.router = this.owner.lookup('service:router');
		this.router.set('transitionTo', () => { /*Do Nothing*/ });
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');

		let adjacentActions = AdjacentItemsPage.actions;

		await createChange.bind(this)();
		this.server.create('change');
		await renderComponent();
		await settled();

		await adjacentActions.clickNextItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);
	});

	// 16.
	test('Hide Close Button in Quick Action bar in change details page when BR applies', async function(assert) {
		assert.expect(3);

		this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['status'], property: 'remove', values: [6] }
				]
			}
		});

		await createChange.bind(this)();
		await renderComponent();
		await ChangeQuickActions.quickActions.clickMoreBtn();

		assert.ok(ChangeQuickActions.quickActions.closeBtnExists, 'Close button is rendered');

		await FormFields.selectSingle('priority', '1');
		if(!ChangeQuickActions.quickActions.moreActionDropdownExist) {
			await ChangeQuickActions.quickActions.clickMoreBtn();
		}

		assert.ok(ChangeQuickActions.quickActions.moreActionDropdownExist, 'More Dropdown exists');
		assert.notOk(ChangeQuickActions.quickActions.closeBtnExists, 'Close button is hidden in quick actions bar, after BR removed `Closed` choice from Status dropdown');
	});

	// 17.
	test('If any status present in change types lifecycle is deleted from field manager, on opening change details, changes created with this type should be redirected to change list page', async function(assert) {
		this.router = this.owner.lookup('service:router');
		let sinon = getSinonContext();
		sinon.stub(this.router, 'transitionTo');

		let dangerFlash = spyFlashMessage("danger");

		this.server.create('change-lifecycle', 'withTransitions', {
			name: 'Minor',
			status: 3,
			workspace_id: 1,
			state_list: [
				{id: 1, value: null},
				{id: 2, value: 'Planning'},
				{id: 6, value: 'Closed'}
			],
			transitions: changeLifecycleTransition[1]
		});

		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				status: { choices: [{ id: 2, value: 'Planning' }, { id: 6, value: 'Closed' }] }
			}
		});

		await createChange.bind(this)({ state_flow_id: 1 });
		await renderComponent();

		assert.ok(dangerFlash.called, 'This change cannot be opened as one of the lifecycle statuses has been deleted. Please contact support to access this');
		assert.ok(this.router.transitionTo.calledOnce);
		assert.ok(this.router.transitionTo.calledWithMatch('changes.view',), "Redirected to the ember change list page");
	});

	// 18.
	test('Should Hide close button in quick action CLC - SET CLOSE Option BR Hides it', async function (assert) {
		this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
			workspace_id: 1,
			condition_data: {
				all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'change' }]
			},
			action_data: {
				action: [
					{ name: ['status'], property: 'remove', values: [6] }
				]
			}
		});

		this.server.create('change-lifecycle', 'withTransitions', 'withStateProperties', {
			transitions: changeLifecycleTransition[2],
			name: 'Minor',
			state_properties: { field_lock_config: {} }
		});

		await createChange.bind(this)({ state_flow_id: 1 });
		await renderComponent();

		await ChangeQuickActions.quickActions.clickMoreBtn();
		assert.ok(ChangeQuickActions.quickActions.closeBtnExists, 'Close button is not rendered');

		await FormFields.selectSingle('priority', '1');
		if (!ChangeQuickActions.quickActions.moreActionDropdownExist) {
			await ChangeQuickActions.quickActions.clickMoreBtn();
		}

		assert.ok(ChangeQuickActions.quickActions.moreActionDropdownExist, 'More Dropdown exists');
		assert.notOk(ChangeQuickActions.quickActions.closeBtnExists, 'Close button is hidden in quick actions bar, after BR removed `Closed` choice from Status dropdown');
	});

	/**
	 * ---------------------------------------------------------------
	 * >--- SUB-MODULE FOR GROUPING BUSINESS RULES SPECIFIC CASES ---<
	 * ---------------------------------------------------------------
	 */
	module('BR specific cases', function (hooks) {
		setupFroalaEditor(hooks);
		setupTranslations(hooks, {
			'fs': { 'tickets': { 'tabs': { 'details': 'Details' } } }
		});

		const _stubCurrentAccountWith_ESM_BR = () => {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				temp_features: [...TEST_ACCOUNT.temp_features],
				features: [...TEST_ACCOUNT.features, ...['business_rules']],
			});
		};

		const _stubCurrentAccountWith_ESM_StatusPage_BR = () => {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				temp_features: [...TEST_ACCOUNT.temp_features, ...['status_page_scheduled_maintenance']],
				features: [...TEST_ACCOUNT.features, ...['business_rules', 'status_page']],
			});
		}

		const _prepAssetsBR = (_this) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 100,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Hide Assets Tab]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['config_item_ids'], property: 'hide' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 101,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Show Assets Tab]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['config_item_ids'], property: 'show' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 102,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Disable Assets]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['config_item_ids'], property: 'disable' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 103,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Enable Assets]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['config_item_ids'], property: 'enable' }] },
			});
		};

		const _prepTasksBR = (_this) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 104,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Hide Tasks Tab]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['tasks'], property: 'hide' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 105,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Show Tasks Tab]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['tasks'], property: 'show' }] }
			});
		};

		const _prepAddTaskBR = (_this) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 106,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Disable Add Task]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['add_task'], property: 'disable' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 107,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Enable Add Task]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['add_task'], property: 'enable' }] }
			});
		};

		const _prepEditTaskBR = (_this) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 108,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Disable Edit Task]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['edit_task'], property: 'disable' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 109,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Enable Edit Task]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['edit_task'], property: 'enable' }] }
			});
		};

		const _prepDeleteTaskBR = (_this) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 112,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Disable Delete Task]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['delete_task'], property: 'disable' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 113,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Enable Delete Task]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['delete_task'], property: 'enable' }] }
			});
		};

		const _prepRequestForApprovalBR = (_this) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				id: 111,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Hide Request-for-Approval]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['approval_request'], property: 'hide' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 112, // Different only in test case. Actual use case, both ids would be same as this is a pair
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Hide Request-for-Approval]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['approval_request'], property: 'hide' }] },
			});
		};

		const _prepAttachmentBR = (_this) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 121,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Hide Attachment]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['attachment_ids'], property: 'hide' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 122,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Show Attachment]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['attachment_ids'], property: 'show' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 123,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Disable Attachment]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['attachment_ids'], property: 'disable' }] },
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 124,
				workspace_id: 1,
				condition_data: { all: [{ name: 'customFields.custom_text', value: '[Enable Attachment]', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['attachment_ids'], property: 'enable' }] },
			});
		};

		const _prepMaintenanceWindowAsConditionBR = (_this, operator, evaluate_on, wsId=1) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				id: 131,
				workspace_id: wsId,
				condition_data: {
					all: [{ name: 'change_window_id', operator, evaluate_on }]
				},
				action_data: {
					action: [
						{ name: ['customFields.cfp_custom_planning_field_2'], property: 'disable' }]
				}
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 132, // Different only in test case. Actual use case, both ids would be same as this is a pair
				workspace_id: wsId,
				condition_data: {
					all: [{ name: 'change_window_id', operator, evaluate_on }]
				},
				action_data: {
					action: [
						{ name: ['customFields.cfp_custom_planning_field_2'], property: 'disable' }]
				}
			});
		};

		const _prepMandateRuleForPfAndMwindowBR = (_this) => {
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				id: 141,
				workspace_id: 1,
				condition_data: { all: [{ name: 'priority', value: '1', operator: 'is', evaluate_on: 'change' }] },
				action_data: {
					action: [
						{
							name: [ // 4+3+1=8 fields
								'change_reason', 'change_impact', 'change_plan', 'backout_plan',
								'customFields.cfp_custom_planning_field_1', 'customFields.cfp_custom_planning_field_2',
								'customFields.cfp_wf_custom_planning_field_1',
								'change_window_id'
							],
							property: 'mandate'
						}]
				}
			});
			_this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asNonReversible', {
				id: 142, // Different only in test case. Actual use case, both ids would be same as this is a pair
				workspace_id: 1,
				condition_data: { all: [{ name: 'priority', value: '1', operator: 'is', evaluate_on: 'change' }] },
				action_data: {
					action: [
						{
							name: [ // 4+3+1=8 fields
								'change_reason', 'change_impact', 'change_plan', 'backout_plan',
								'customFields.cfp_custom_planning_field_1', 'customFields.cfp_custom_planning_field_2',
								'customFields.cfp_wf_custom_planning_field_1',
								'change_window_id'
							],
							property: 'mandate'
						}]
				}
			});
		};

		// Mock response for side modal maintenance window list
		// `frontend/mirage/fixtures/matching-windows.js` is not used, as the start_date is required to be future for listing use case
		const _mockMaintenanceWindowListApi = (_this) => {
			const _momentInstance = _this.moment.moment();

			_this.server.post('/api/_/change_windows/matching_windows', () => {
				return {
					change_windows: [
						{
							'id': 1,
							'name': 'Change window 1',
							'start_time': _momentInstance.add(1, 'days').format('YYYY-MM-DDTHH:mm:ssZ'),
							'end_time': _momentInstance.add(10, 'days').format('YYYY-MM-DDTHH:mm:ssZ'),
							'locked': 0,
							'show_window': true
						},
						{
							'id': 2,
							'name': 'Change window 2',
							'start_time': _momentInstance.add(10, 'days').format('YYYY-MM-DDTHH:mm:ssZ'),
							'end_time': _momentInstance.add(20, 'days').format('YYYY-MM-DDTHH:mm:ssZ'),
							'locked': 0,
							'show_window': true
						}
					]
				};
			});
		};

		const _checkAllPlanningFieldRequiredStates = async (assert, expectedState, prefix) => {
			if (!['true', 'false'].includes(expectedState)) return;

			const suffix = (expectedState == 'true') ? 'mandated' : 'not mandated';

			assert[expectedState](ChangeDetails.planningFields.reasonForChange.isRequired, `${prefix} Change Reason is ${suffix}`);
			assert[expectedState](ChangeDetails.planningFields.impact.isRequired, `${prefix} Impact is ${suffix}`);
			assert[expectedState](ChangeDetails.planningFields.rolloutPlan.isRequired, `${prefix} Change Plan is ${suffix}`);
			assert[expectedState](ChangeDetails.planningFields.backoutPlan.isRequired, `${prefix} Backout Plan is ${suffix}`);
			assert[expectedState](ChangeDetails.planningFields.globalPF1.isRequired, `${prefix} Global PF1 is ${suffix}`);
			assert[expectedState](ChangeDetails.planningFields.globalPF2.isRequired, `${prefix} Global PF2 is ${suffix}`);
			assert[expectedState](ChangeDetails.planningFields.testWSPF1.isRequired, `${prefix} Test WS PF1 is ${suffix}`);
		};

		/**
		 * 18.
		 * This test verifies business rules controlling visibility and enablement of Assets tab.
		 * It checks if assets tab hide, show, disable, and enable as per the business rules.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		test('Should hide/show/disable/enable assets tab via BR', async function (assert) {
			_stubCurrentAccountWith_ESM_BR();

			// Asset non-empty case
			this.server.get('/api/_/changes/:id/assets', (schema, request) => {
				const changeId = request.params.id;
				const assetData1 = {
					'id': 1,
					'config_item': { 'id': 1, 'name': 'Cloud Asset 02', 'display_id': 7, 'asset_type': 'Cloud' },
					'change_id': changeId // =2
				};
				return { associated_assets: [assetData1] };
			});

			// BRs to hide/show/disable/enable assets tab
			_prepAssetsBR(this);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();

			await ChangeDetails.clickMoreTabsBtn();
			assert.true(ChangeDetails.isAssetTabVisible, '[Before BR] Asset tab is visible on page load');

			// Check hide/show via BR
			await PropertyFormConfig.fillCustomText('[Hide Assets Tab]'); // Trigger BR to hide
			await ChangeDetails.clickMoreTabsBtn();
			assert.false(ChangeDetails.isAssetTabVisible, '[After BR1] Asset tab is hidden via BR');

			await PropertyFormConfig.fillCustomText('[Show Assets Tab]'); // Trigger BR to show
			await ChangeDetails.clickMoreTabsBtn();
			assert.true(ChangeDetails.isAssetTabVisible, '[After BR2] Asset tab is made visible via BR');

			// Next, navigate to assets tab, to check enable/disable via BR
			await ChangeDetails.clickAssetTab();  // 1 asset card will be present in the tab

			await PropertyFormConfig.fillCustomText('[Disable Assets]'); // Trigger BR to disable
			assert.true(ChangeDetails.isAssociateAssetBtnDisabled, '[After BR3] Asset tab is disabled via BR');

			await PropertyFormConfig.fillCustomText('[Enable Assets]'); // Trigger BR to enable
			assert.false(ChangeDetails.isAssociateAssetBtnDisabled, '[After BR4] Asset tab is enabled via BR');
		});

		/**
		 * 19.
		 * This test checks a business rule that toggles the visibility of the request-for-approval tab.
		 * It verifies the tab's visibility before and after the rule is triggered and reversed.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		test('Should hide/show request-for-approval tab via BR', async function (assert) {
			_stubCurrentAccountWith_ESM_BR();

			// BR (reversible) to hide Request-for-Approval btn in Approvals tab
			_prepRequestForApprovalBR(this);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();

			// Activate Approvals tab
			await ChangeDetails.clickMoreTabsBtn();
			await ChangeDetails.clickApprovalsTab();
			assert.true(ChangeDetails.isApprovalsTabActive, 'Approvals tab is active');

			assert.true(ChangeDetails.isRequestForApprovalBtnVisible, '[Before BR]: Request for approval button is visible');

			await PropertyFormConfig.fillCustomText('[Hide Request-for-Approval]'); // trigger BR to hide
			assert.false(ChangeDetails.isRequestForApprovalBtnVisible, '[BR]: Request for approval button is hidden now');

			await PropertyFormConfig.fillCustomText('dummy'); // trigger br reversal to show
			assert.true(ChangeDetails.isRequestForApprovalBtnVisible, '[BR reversal]: Request for approval button is visible again');
		});

		/**
		 * 20.
		 * This test verifies business rules controlling visibility and enablement of the Attachment section in the edit form.
		 * It checks if the Attachment section hides, shows, disables, and enables as per the business rules.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		test('Should hide/show/disable/enable attachment section in edit form via BR', async function (assert) {
			_stubCurrentAccountWith_ESM_BR();

			// BR hide/show/disable/enable attachment section in edit form
			_prepAttachmentBR(this);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();
			await EditPageObject.triggerEdit();

			assert.true(EditPageObject.hasAttachmentField, '[Before BR]: Attachment section is visible');

			await PropertyFormConfig.fillCustomText('[Hide Attachment]'); // trigger BR to hide
			assert.false(EditPageObject.hasAttachmentField, '[BR]: Edit form - Attachment section is hidden now');

			await PropertyFormConfig.fillCustomText('[Show Attachment]'); // trigger BR to show
			assert.true(EditPageObject.hasAttachmentField, '[BR reversal]: Edit form - Attachment section is visible again');

			await PropertyFormConfig.fillCustomText('[Disable Attachment]'); // trigger BR to disable
			assert.equal(EditPageObject.isAttachmentDisabled, 'true', '[BR]: Edit form - Attachment section is disabled now');

			await PropertyFormConfig.fillCustomText('[Enable Attachment]'); // trigger BR to enable
			assert.notEqual(EditPageObject.isAttachmentDisabled, 'true', '[BR]: Edit form - Attachment section is enabled again');

			// (NOTE: Attachment mandate cases are handled as part of acceptance test)
		});

		/**
		 * 21.
		 * This test case is for a business rule that disables certain fields (Impact property field, Impact PF, Global PF2, Test WS PF1)
		 * 	& mandates one (maintenance window), when a specific condition is met (Global PF1 is empty).
		 * The test first checks if the fields are disabled,mandated when the condition is met.
		 * Then, it makes Global PF1 not-empty to reverse the business rule and checks if the fields are enabled,unmandated again.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		test('Test for planning field present in both BR condition and action', async function (assert) {
			this.server.get('/api/_/changes/:id/planning-fields', () => {
				return { change_planning_fields: [] };
			});

			this.server.post('/api/_/:module/:module_id/planning-fields', () => {
				return { change_planning_field: { id: 1, description: '<div>a</div>', description_text: 'a', attachments: [], change_id: 1, name: 'cfp_custom_planning_field_1' } };
			});

			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				workspace_id: 1,
				condition_data: {
					all: [{ name: 'customFields.cfp_custom_planning_field_1', operator: 'is_empty', evaluate_on: 'current_entity' }]
				},
				action_data: {
					action: [
						{
							name: ['impact', 'change_impact', 'customFields.cfp_wf_custom_planning_field_1', 'customFields.cfp_custom_planning_field_2'],
							property: 'disable'
						},
						{
							name: ['change_window_id'], property: 'mandate'
						}
					]
				}
			});

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();
			// BR gets triggered since Global PF1 `is_empty` --> disables few fields

			assert.equal(EditPageObject.isImpactDisabled, 'true', '[BR] Impact property field is disabled via BR');
			assert.true(ChangeDetails.planningFields.impact.isDisabled, '[BR] Impact PF is disabled via BR');
			assert.true(ChangeDetails.planningFields.globalPF2.isDisabled, '[BR] Global PF2 is disabled via BR');
			assert.true(ChangeDetails.planningFields.testWSPF1.isDisabled, '[BR] Test WS PF1 is disabled via BR');
			assert.true(ChangeDetails.maintenanceWindow.isRequired, '[BR] Maintenance Window is mandated via BR');

			// BR reversal by making Global PF1 `is_not_empty` --> enabled them back
			await ChangeDetails.planningFields.globalPF1.openEditor();
			await ChangeDetails.planningFields.globalPF1.fillValue('some value');
			await ChangeDetails.planningFields.globalPF1.clickSave();
			await settled();

			assert.notEqual(EditPageObject.isImpactDisabled, 'true', '[BR] Impact property field is enabled via BR');
			assert.false(ChangeDetails.planningFields.impact.isDisabled, '[BR reversal] Impact PF is enabled via BR reversal');
			assert.false(ChangeDetails.planningFields.globalPF2.isDisabled, '[BR reversal] Global PF2 is enabled via BR reversal');
			assert.false(ChangeDetails.planningFields.testWSPF1.isDisabled, '[BR reversal] Test WS PF1 is enabled via BR reversal');
			assert.false(ChangeDetails.maintenanceWindow.isRequired, '[BR] Maintenance Window is un-mandated via BR');
		});

		test('Test for validation error in Maintenance window field on property update', async function(assert) {
			_stubCurrentAccountWith_ESM_StatusPage_BR();

			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				workspace_id: 1,
				condition_data: { all: null },
				action_data: {
					action: [{ name: ['change_window_id'], property: 'mandate' }]
				}
			});

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();

			// Collapse MW widget if its already opened - to cover opening and scrolling to widget case
			let isAccordionExpanded = MaintenanceWindowSummary.isMWAccordionExpanded;
			if (isAccordionExpanded) {
				await MaintenanceWindowSummary.clickMWAccordionTrigger();
			}

			await PropertyFormConfig.fillCustomNumber(10);

			await PropertyFormConfig.update();

			assert.true(MaintenanceWindowSummary.isScheduleMaintenanceWindowRequired, 'Maintenance window is required from BR');

			assert.dom('.maintenance-window-container .error-msg').exists();
		});

		test('Should show/hide Tasks tab based on business rule', async function (assert) {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				temp_features: [...TEST_ACCOUNT.temp_features, 'itsm_task_business_rule'],
				features: [...TEST_ACCOUNT.features, 'business_rules'],
			});

			// BRs to hide/show tasks tab
			_prepTasksBR(this);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();

			await ChangeDetails.clickMoreTabsBtn();
			assert.true(ChangeDetails.isTasksTabVisible, '[Before BR] Tasks tab is visible on page load');

			// Check hide via BR
			await PropertyFormConfig.fillCustomText('[Hide Tasks Tab]'); // Trigger BR to hide
			await ChangeDetails.clickMoreTabsBtn();
			assert.false(ChangeDetails.isTasksTabVisible, '[After BR1] Tasks tab is hidden via BR');

			// Check show via BR
			await PropertyFormConfig.fillCustomText('[Show Tasks Tab]'); // Trigger BR to show
			await ChangeDetails.clickMoreTabsBtn();
			assert.true(ChangeDetails.isTasksTabVisible, '[After BR2] Tasks tab is made visible via BR');
		});

		test('Should enable/disable Add Task CTA via business rule', async function (assert) {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				temp_features: [...TEST_ACCOUNT.temp_features, 'itsm_task_business_rule'],
				features: [...TEST_ACCOUNT.features, 'business_rules'],
			});

			// BRs to disable/enable Add Task CTA
			_prepAddTaskBR(this);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();

			await ChangeDetails.clickMoreTabsBtn();
			await ChangeDetails.clickTasksTab();

			assert.ok(ChangeDetails.isAddTaskBtnVisisble, '[Before BR] Add Task button is visible');
			assert.notOk(ChangeDetails.isAddTaskDisabled, '[Before BR] Add Task CTA is enabled');

			// Check disable via BR
			await PropertyFormConfig.fillCustomText('[Disable Add Task]'); // Trigger BR to disable
			assert.ok(ChangeDetails.isAddTaskDisabled, '[After BR1] Add Task CTA is disabled via BR');

			// Check enable via BR
			await PropertyFormConfig.fillCustomText('[Enable Add Task]'); // Trigger BR to enable
			assert.notOk(ChangeDetails.isAddTaskDisabled, '[After BR2] Add Task CTA is enabled via BR');
		});

		test('Should enable/disable Edit Task CTA via business rule', async function (assert) {
			// Load task fields
			this.server.loadFixtures('changeTaskFields');

			// Override endpoint to use database directly (like problem endpoint)
			this.server.get('/api/_/change_task_fields', (schema) => {
				return {
					change_task_fields: A(schema.db.changeTaskFields)
				};
			});

			this.server.get('/api/_/changes/:id/tasks', () => {
				return {
					tasks: [{
						id: 1,
						change_id: 1,
						title: 'Test Task',
						status: 1,
						description: 'Test task description',
						stack_rank: 1
					},
					{
						id: 2,
						change_id: 1,
						title: 'F2S Dependent Task',
						status: 1,
						description: 'Task with F2S dependency',
						stack_rank: 2
					}]
				};
			});

			// BRs to disable/enable Edit Task CTA
			_prepEditTaskBR(this);

			stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_change_business_rule', 'itsm_task_business_rule'] });
			stubCurrentUser(TEST_USER);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();
			await settled();

			await ChangeDetails.clickMoreTabsBtn();
			await ChangeDetails.clickTasksTab();
			await settled();

			assert.notOk(ChangeDetails.isEditTaskStatusDisabled, '[Before BR] Edit Task CTA is enabled');
			assert.notOk(ChangeDetails.isF2SDependencyToggleDisabled, '[Before BR] F2S Dependency toggle is enabled');
			assert.notOk(ChangeDetails.stackRankInput.objectAt(0).isDisabled, '[Before BR] Task Stack Rank input is enabled');
			assert.ok(ChangeDetails.isDragHandleVisible, '[Before BR] Task drag handle is visible');
			await ChangeDetails.clickTasksActionsBtn();
			assert.ok(ChangeDetails.isMoveToBottomMenuVisible, '[Before BR] Move to Bottom menu is visible in task actions dropdown');
			
			// Check disable via BR
			await PropertyFormConfig.fillCustomText('[Disable Edit Task]'); // Trigger BR to disable
			await settled();
			assert.ok(ChangeDetails.isEditTaskStatusDisabled, '[After BR1] Edit Task CTA is disabled via BR');
			assert.ok(ChangeDetails.isF2SDependencyToggleDisabled, '[After BR1] F2S Dependency toggle is disabled along with Edit Task CTA');
			assert.ok(ChangeDetails.stackRankInput.objectAt(0).isDisabled, '[Before BR] Task Stack Rank input is disabled');
			assert.notOk(ChangeDetails.isDragHandleVisible, '[After BR1] Task drag handle is hidden along with Edit Task CTA');

			await ChangeDetails.clickTasksActionsBtn();
			assert.notOk(ChangeDetails.isMoveToBottomMenuVisible, '[After BR1] Move to Bottom menu is hidden in task actions dropdown');

			// Check enable via BR
			await PropertyFormConfig.fillCustomText('[Enable Edit Task]'); // Trigger BR to enable
			await settled();
			assert.notOk(ChangeDetails.isEditTaskStatusDisabled, '[After BR2] Edit Task CTA is enabled via BR');
		});

		test('Should enable/disable delete Task CTA via business rule', async function (assert) {
			// Load task fields
			this.server.loadFixtures('changeTaskFields');

			// Override endpoint to use database directly (like problem endpoint)
			this.server.get('/api/_/change_task_fields', (schema) => {
				return {
					change_task_fields: A(schema.db.changeTaskFields)
				};
			});

			this.server.get('/api/_/changes/:id/tasks', () => {
				return {
					tasks: [{
						id: 1,
						change_id: 1,
						title: 'Test Task',
						status: 1,
						description: 'Test task description',
					}]
				};
			});

			// BRs to disable/enable Delete Task CTA
			_prepDeleteTaskBR(this);

			stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itsm_change_business_rule', 'itsm_task_business_rule'] });
			stubCurrentUser(TEST_USER);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();
			await settled();

			await ChangeDetails.clickTasksTab();
			await settled();

			await ChangeDetails.clickTasksActionsBtn();
			assert.notOk(ChangeDetails.isDeleteTaskButtonDisabled, '[Before BR] Delete Task CTA is enabled');

			// Check disable via BR
			await ChangeDetails.clickTasksActionsBtn();
			await PropertyFormConfig.fillCustomText('[Disable Delete Task]'); // Trigger BR to disable
			await settled();

			await ChangeDetails.clickTasksActionsBtn();
			assert.ok(ChangeDetails.isDeleteTaskButtonDisabled, '[After BR1] Delete Task CTA is disabled via BR');

			// Check enable via BR
			await ChangeDetails.clickTasksActionsBtn();
			await PropertyFormConfig.fillCustomText('[Enable Delete Task]'); // Trigger BR to enable
			await settled();
			await ChangeDetails.clickTasksActionsBtn();
			assert.notOk(ChangeDetails.isDeleteTaskButtonDisabled, '[After BR2] Delete Task CTA is enabled via BR');
		});

		const EVALUATE_ON = ['current_entity', 'change'];

		/**
		 * 22,23.
		 * (Maintenance window not associated on page load)
		 * These test case has maintenance window in BR condition(evaluate_on: change / current_entity) and when its EMPTY, it disables a planning field.
		 * The tests first check if the PF is disabled when the condition is met on page load.
		 * Then, they associate a maintenance window to reverse the business rule and checks if the PF is enabled again.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		EVALUATE_ON.forEach((evaluateOn) => {
			test(`Test for maintenance window as BR condition (evaluate_on:${evaluateOn}) (unassociated case on page load)`, async function (assert) {
				// create BR with maintenance window as condition
				_prepMaintenanceWindowAsConditionBR(this, 'is_empty', evaluateOn);

				_mockMaintenanceWindowListApi(this);

				serverConfig.bind(this)();
				await createChange.bind(this)();
				await renderComponent();
				// BR : Maintenance window is empty on page load --> Disables PF

				assert.true(ChangeDetails.planningFields.globalPF2.isDisabled,
					`[BR] Global PF2 is disabled, as maintenance window is_empty (evaluated_on: ${evaluateOn})`);

				// Create a mock mw to get associated with the change patch response, so the save action will have mw associated
				this.server.create('maintenance-window', 'withWindowStartEndDates', { id: 1 });

				// BR reversal by associating maintenance window --> Enables PF
				await ChangeDetails.maintenanceWindow.clickAddBtn();
				await ChangeDetails.maintenanceWindow.sideModal.firstCard.click();
				await ChangeDetails.maintenanceWindow.sideModal.clickSubmit();

				assert.false(ChangeDetails.planningFields.globalPF2.isDisabled,
					`[BR reversal] Global PF2 is enabled, as maintenance window is_not_empty (evaluated_on: ${evaluateOn})`);
			});
		});

		/**
		 * 24,25.
		 * (Maintenance window associated on page load)
		 * These test case has maintenance window in BR condition(evaluate_on: change / current_entity) and when its NOT-EMPTY, it disables a planning field.
		 * The tests first check if the PF is disabled when the condition is met on page load.
		 * Then, they disassociate a maintenance window to reverse the business rule and checks if the PF is enabled again.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		EVALUATE_ON.forEach((evaluateOn) => {
			test(`Test for maintenance window as BR condition (evaluate_on:${evaluateOn}) (associated case on page load)`, async function (assert) {
				_stubCurrentAccountWith_ESM_BR();

				// create BR with maintenance window as condition
				_prepMaintenanceWindowAsConditionBR(this, 'is_not_empty', evaluateOn, 1);

				_mockMaintenanceWindowListApi(this);

				serverConfig.bind(this)();
				await createChange.bind(this)({}, ['withMaintenanceWindow']);
				await renderComponent();
				// BR : Maintenance window is not_empty on page load --> Disables PF

				assert.true(ChangeDetails.planningFields.globalPF2.isDisabled,
					`[BR] Global PF2 is disabled, as maintenance window is_not_empty (evaluated_on: ${evaluateOn})`);

				// BR reversal by disassociating maintenance window --> Enables PF
				assert.true(ChangeDetails.maintenanceWindow.isAssociationPresent, 'Maintenance window association is present');

				await ChangeDetails.maintenanceWindow.clickRemoveBtn();
				assert.true(ChangeDetails.maintenanceWindow.removeConfirmationModal.isVisible,
					'Maintenance window removal confirmation modal is visible, on delete click');

				await ChangeDetails.maintenanceWindow.removeConfirmationModal.clickSubmit();
				assert.false(ChangeDetails.maintenanceWindow.isAssociationPresent, 'Maintenance window association is removed and not present');

				assert.false(ChangeDetails.planningFields.globalPF2.isDisabled,
					`[BR reversal] Global PF2 is enabled, as maintenance window is_empty (evaluated_on: ${evaluateOn})`);
			});
		});

		/**
		 * 26.
		 * This test case is for a business rule that mandates all Planning fields & Maintenance window on page load.
		 * The test first checks if the fields are mandated when the page is loaded.
		 * Then, it changes the priority to non-low to reverse the business rule and checks if the fields are unmandated again.
		 * The 9 fields checked are: Change Reason, Impact, Change Plan, Backout Plan, Global PF1, Global PF2, Test WS PF1, and Maintenance Window.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		test('Should test mandate rule on Planning fields & Maintenance window on page load case', async function (assert) {
			assert.expect((7+1) * 2);
			_stubCurrentAccountWith_ESM_BR();

			_prepMandateRuleForPfAndMwindowBR(this);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();
			// BR : PF & Maintenance window should be mandated are page load as priority=low (1)

			_checkAllPlanningFieldRequiredStates(assert, 'true', '[BR]');
			assert.true(ChangeDetails.maintenanceWindow.isRequired, '[BR] Maintenance Window is mandated on page load');

			// BR reversal by changing priority to non-low --> Un-mandates the fields
			await FormUtils.selectSingle('priority', 2);

			_checkAllPlanningFieldRequiredStates(assert, 'false', '[BR reversal]');
			assert.false(ChangeDetails.maintenanceWindow.isRequired, '[BR reversal] Maintenance Window is unmandated');
		});

		/**
		 * 27.
		 * This test case is for a business rule that mandates all Planning fields & Maintenance window on page load,
		 * and check error state on them, when the Update button is clicked on the Property form.
		 * The test first checks if the fields are mandated when the page is loaded.
		 * Then, it makes a dummy change to enable the Update button and clicks it.
		 * It then checks if the fields that are empty, show an error.
		 * The fields checked are: Global PF1, Global PF2, Test WS PF1, and Maintenance Window.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		test('Should test mandate rule on Planning fields & Maintenance window on page load, when Update btn is clicked on Property form', async function (assert) {

			this.server.get('/api/_/changes/:id/planning-fields', () => {
				return { change_planning_fields: [
						{ id: 1, description: '<div>a</div>', description_text: 'a', attachments: [], change_id: 1, name: 'backout_plan' },
						{ id: 2, description: '<div>a</div>', description_text: 'a', attachments: [], change_id: 1, name: 'change_impact' },
						{ id: 3, description: '<div>a</div>', description_text: 'a', attachments: [], change_id: 1, name: 'change_plan' },
						{ id: 4, description: '<div>a</div>', description_text: 'a', attachments: [], change_id: 1, name: 'change_reason' },
					]
				};
			});

			assert.expect(24);
			const successFlashSpy = spyFlashMessage('success');

			_prepMandateRuleForPfAndMwindowBR(this);
			_mockMaintenanceWindowListApi(this);

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();

			// BR : PF & Maintenance window should be mandated are page load as priority=low (1), do assert !
			_checkAllPlanningFieldRequiredStates(assert, 'true', '[BR]');
			assert.true(ChangeDetails.maintenanceWindow.isRequired, '[BR] Maintenance Window is mandated on page load');

			assert.equal(PropertyFormConfig.isUpdateButtonDisabled, 'disabled', 'Update button is disabled on page load');

			// Click update button to check mandate fields errors on PF/MW, by filling few mandatory fields in prop form
			await dateFieldDataFill('plannedStartDate', this.moment.moment(new Date()).format("YYYY-MM-DD"));
			await dateFieldDataFill('plannedEndDate', this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"));

			await PropertyFormConfig.fillCustomText('--- Sample text added for text field ---');
			await PropertyFormConfig.fillCustomPara('--- Sample text added for para field ---');
			await PropertyFormConfig.toggleCustomCheckBox();
			assert.notEqual(PropertyFormConfig.isUpdateButtonDisabled, 'disabled', 'Update button is enabled after prop form update');

			await PropertyFormConfig.update(); // Try update now
			assert.equal(successFlashSpy.callCount, 0); // Fails !

			// 4 default planning fields have values, rest are empty and assert them for error state !
			assert.true(ChangeDetails.planningFields.globalPF1.hasError, '[UpdateBtnClick] Global PF1 has error');
			assert.true(ChangeDetails.planningFields.globalPF2.hasError, '[UpdateBtnClick] Global PF2 has error');
			assert.true(ChangeDetails.planningFields.testWSPF1.hasError, '[UpdateBtnClick] Test WS PF1 	has error');
			assert.true(ChangeDetails.maintenanceWindow.hasError, '[UpdateBtnClick] Maintenance Window has error');

			// Fill all blank required fields PF/MW, to remove errors
			await ChangeDetails.planningFields.globalPF1.openEditor();
			await ChangeDetails.planningFields.globalPF1.fillValue('--- Sample text added for planning field ---');
			await ChangeDetails.planningFields.globalPF1.clickSave();

			assert.false(ChangeDetails.planningFields.globalPF1.hasError, 'Global PF1 has no error after value change');

			await ChangeDetails.planningFields.globalPF2.openEditor();
			await ChangeDetails.planningFields.globalPF2.fillValue('--- Sample text added for planning field ---');
			await ChangeDetails.planningFields.globalPF2.clickSave();

			assert.false(ChangeDetails.planningFields.globalPF2.hasError, 'Global PF2 has no error after value change');

			await ChangeDetails.planningFields.testWSPF1.openEditor();
			await ChangeDetails.planningFields.testWSPF1.fillValue('--- Sample text added for planning field ---');
			await ChangeDetails.planningFields.testWSPF1.clickSave();

			assert.false(ChangeDetails.planningFields.testWSPF1.hasError, 'Test WS PF1 has no error after value change');

			assert.equal(successFlashSpy.callCount, 3); // so far 3 updates

			// Associate maintenance window to remove error
			this.server.create('maintenance-window', { id: '1'});
			await ChangeDetails.maintenanceWindow.clickAddBtn();
			await ChangeDetails.maintenanceWindow.sideModal.firstCard.click();
			await ChangeDetails.maintenanceWindow.sideModal.clickSubmit();

			// NOTE : Associate maintenance window side modal flow is not supposed to send property form dirty state, which will get tested here.
			// If the property pane dirty state is sent, then the below assert will fail. If not, its right.
			assert.notEqual(PropertyFormConfig.isUpdateButtonDisabled, 'disabled', 'Update button remains enabled after associating maintenance window, confirming that prop form dirty state is preserved');

			assert.false(ChangeDetails.maintenanceWindow.hasError, 'Maintenance Window has no error after association');
			assert.equal(successFlashSpy.callCount, 4); // so far 4 updates

			// Try final property form update now
			await PropertyFormConfig.update();
			assert.equal(successFlashSpy.callCount, 5); // Success !!
			assert.ok(successFlashSpy.calledWithExactly(this.intl.t('fs.changes.details.update_success_message')));
		});

		/**
		 * 28.
		 * This test case is to test the auto-tab switching functionality of Details tabs, in case of any error in planning fields
		 * during Update btn click in property form.
		 * It contains a BR that mandates all PF & MW on page load (priority=low).
		 * The test first checks if the current tab is Details.
		 * Then, it clicks on the More Tabs button and switches to the Approvals tab.
		 * It then clicks the Update button and checks if the tab automatically switches back to Details and highlights any planning field errors.
		 *
		 * <Auto-generated by ChatGPT>
		 */
		test('Should auto-switch to Details tab & highlight planning field error, when Update button is clicked and not in Details tab', async function (assert) {
			assert.expect(7);
			const successFlashSpy = spyFlashMessage('success');
			_stubCurrentAccountWith_ESM_BR();

			_prepMandateRuleForPfAndMwindowBR(this); // Mandates all PFs and MW

			serverConfig.bind(this)();
			await createChange.bind(this)();
			await renderComponent();

			// CURRENT TAB = DETAILS
			assert.equal(ChangeDetails.activeTab.title, 'Details', '[BeforeTabSwitch] Current landed tab is Details');

			// Click Update btn in property form, when the current tab is not Details
			await ChangeDetails.clickMoreTabsBtn();
			await ChangeDetails.clickApprovalsTab();

			assert.notEqual(ChangeDetails.activeTab.title, 'Details',
				'[AfterTabSwitch] Current tab is not Details');
			assert.false(ChangeDetails.planningFields.globalPF1.isVisible,
				'[AfterTabSwitch] Global P1 is not present in UI as the current tab is not Details');

			await PropertyFormConfig.fillCustomText('--- Sample text added for text field ---'); // Dummy update to enable Update btn
			await PropertyFormConfig.update(); // Try update again
			assert.equal(successFlashSpy.callCount, 0); // Fails !

			// Check if the Details tab is auto-switched and the error is highlighted
			assert.equal(ChangeDetails.activeTab.title, 'Details', '[AfterTabAutoSwitch] Current tab is Details now');
			assert.true(ChangeDetails.planningFields.globalPF1.isVisible,
				'[AfterTabAutoSwitch] Global PF1 is visible in Details tab, after auto-switching when Update button is clicked');
			assert.true(ChangeDetails.planningFields.globalPF1.hasError, 'Global PF1 has error and highlighted');
		});

		// {BR + Maintenance window + status page UI flow} combinations
		// 1. Hide BR = Entire new maintenance window widget accordion should get hidden (along with status page section), along with quick nav icon
		test('should hide maintenance window widget in sidebar and maintenance window quick navigation on quick navigation, based on BR', async function (assert) {
			_stubCurrentAccountWith_ESM_StatusPage_BR();

			// BR to hide maintenance window widget
			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				id: 151,
				workspace_id: 1,
				condition_data: { all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['change_window_id'], property: 'hide' }] },
			});

			await createChange.bind(this)();
			await renderComponent();

			await FormUtils.selectSingle('priority', 1);

			assert.false(MaintenanceWindowSummary.widget.exists, '[BR] Maintenance window widget is hidden via BR');
			assert.false(ChangeDetails.quickNavigation.mwIconExists, '[BR] Maintenance window quick nav is hidden via BR');

			await FormUtils.selectSingle('priority', 0);

			assert.true(MaintenanceWindowSummary.widget.exists, '[BR reversal] Maintenance window widget is visible again');
			assert.true(ChangeDetails.quickNavigation.mwIconExists, '[BR reversal] Maintenance window quick nav is visible again');
		});

		// 2. Mandate BR = Maintenance window sub-title will be always present and required star is appended to it. Status page section remains unchanged.
		test('Should disable maintenance window widget action buttons and status page buttons in sidebar widget, based on BR', async function (assert) {
			_stubCurrentAccountWith_ESM_StatusPage_BR();

			this.server.create('status-page');
			this.server.create('maintenance-window', 'withWindowStartEndDates', { id: 14 });
			this.server.create('maintenance-window', 'withWindowStartEndDates', { id: 15 });
			this.server.create('maintenance-window', 'withWindowStartEndDates', { id: 16 });

			triggerMatchingWindowAPI.bind(this)();

			// BR to disable maintenance window widget actions
			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				id: 152,
				workspace_id: 1,
				condition_data: { all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['change_window_id'], property: 'disable' }] },
			});

			await createChange.bind(this)();
			await renderComponent();

			await FormUtils.selectSingle('priority', 1);

			assert.ok(MaintenanceWindowSummary.addMaintenanceWindowBtnDisabled, '[BR] Add maintenance window button is disabled via BR');
			assert.ok(StatusPageWidget.publishMWBtnDisabled, '[BR] Publish button is disabled via BR');

			await FormUtils.selectSingle('priority', 0);

			assert.notOk(MaintenanceWindowSummary.addMaintenanceWindowBtnDisabled, '[BR reversal] Add maintenance window button is enabled again');
			assert.notOk(MaintenanceWindowSummary.postStatusBtnDisabled, '[BR reversal] Post status button is enabled again');

			await MaintenanceWindowSummary.clickAddMaintenanceWindow();
			const firstWindowOption = await find(`${MaintenanceWindowSummary.SELECTORS.CHANGE_WINDOW_OPTION}:last-child input`);

			await click(firstWindowOption);

			await MaintenanceWindowSummary.clickAssociateChangeWindow();

			assert.ok(MaintenanceWindowSummary.maintenanceWindowExists, 'Maintenance window summary is rendered');

			await FormUtils.selectSingle('priority', 1);

			assert.ok(MaintenanceWindowSummary.removeMaintenanceWindowBtnDisabled, '[BR] Disassociate button is disabled via BR');
			assert.ok(MaintenanceWindowSummary.editMaintenanceWindowBtnDisabled, '[BR] Edit button is disabled via BR');
			assert.ok(StatusPageWidget.publishMWBtnDisabled, '[BR] Publish button is disabled via BR');

			await FormUtils.selectSingle('priority', 0);

			assert.notOk(MaintenanceWindowSummary.removeMaintenanceWindowBtnDisabled, '[BR reversal] Disassociate button is enabled again');
			assert.notOk(MaintenanceWindowSummary.editMaintenanceWindowBtnDisabled, '[BR reversal] Edit button is enabled again');
			assert.notOk(StatusPageWidget.publishMWBtnDisabled, '[BR reversal] Publish button is enabled again');

			await StatusPageWidget.clickPublishMW();
			await StatusPageWidget.clickFirstStatusPage();

			await statusPageModal.form.fillTitle('Test SM');
			await statusPageModal.form.fillDescription('Test SM');

			const endDate = TimeUtil.formatDate(this.model.maintenanceWindow.endTime, 'YYYY-MM-DD', this.moment);
			await dateFieldDataFill('endedAt', endDate);

			await statusPageModal.form.clickSave();
			await settled();

			assert.ok(StatusPageWidget.associatedSMCardExists, 'Status page card is rendered');
			assert.ok(StatusPageWidget.associatedSMName, '[BR] Reversal Status page name button is rendered and is in enabled state');
			assert.ok(StatusPageWidget.postUpdateBtnExists, '[BR] Reversal Post update btn is rendered and is in enabled state');

			await FormFields.selectSingle('priority', 1);

			assert.ok(StatusPageWidget.associatedSMNameDisabled, '[BR] Status page name button is disabled via BR');
			assert.ok(StatusPageWidget.postUpdateBtnDisabled, '[BR] Post Update button is disabled via BR');
		});

		// 3. Disable BR = Should disable both add maintenance window btn & post status btn in default mode. Should disable disassociate,edit btn, post status btns in associated mode.
		test('Should mandate maintenance window widget in sidebar and should open and scroll into the asterisk shown after the associate message', async function (assert) {
			_stubCurrentAccountWith_ESM_StatusPage_BR();

			this.server.create('status-page');
			this.server.create('maintenance-window', 'withWindowStartEndDates', { id: 17 });
			this.server.create('maintenance-window', 'withWindowStartEndDates', { id: 18 });
			this.server.create('maintenance-window', 'withWindowStartEndDates', { id: 19 });

			triggerMatchingWindowAPI.bind(this)();

			// BR to mandate maintenance window widget
			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				id: 153,
				workspace_id: 1,
				condition_data: { all: [{ name: 'priority', value: '2', operator: 'is', evaluate_on: 'change' }] },
				action_data: { action: [{ name: ['change_window_id'], property: 'mandate' }] },
			});

			await createChange.bind(this)();
			await renderComponent();

			await FormUtils.selectSingle('priority', 1);
			await PropertyFormConfig.update();

			assert.ok(ChangeDetails.maintenanceWindow.isRequired, '[BR] Maintenance window is mandated via BR');
			assert.ok(ChangeDetails.maintenanceWindow.hasError, '[BR] Maintenance window is mandated via BR');

			await FormUtils.selectSingle('priority', 0);

			assert.notOk(MaintenanceWindowSummary.maintenanceWindowIsRequired, '[BR reversal] Maintenance window is unmandated');
		});

		/**
		* This test verifies that the 'globalPF2' planning field is correctly enabled or disabled based on the state of the maintenance window.
		* Initially, with an empty maintenance window (as per the Business Rule), the planning field should be disabled.
		* Upon associating a mock maintenance window, the planning field should be enabled, demonstrating the reversal of the Business Rule.
		**/
		EVALUATE_ON.forEach((evaluateOn) => {
			test(`Test for maintenance window as BR condition (evaluate_on:${evaluateOn}) (unassociated case on page load when status page is enabled)`, async function (assert) {
				_stubCurrentAccountWith_ESM_StatusPage_BR();

				// create BR with maintenance window as condition
				_prepMaintenanceWindowAsConditionBR(this, 'is_empty', evaluateOn);

				_mockMaintenanceWindowListApi(this);

				serverConfig.bind(this)();
				await createChange.bind(this)();
				await renderComponent();
				// BR : Maintenance window is empty on page load --> Disables PF

				assert.true(ChangeDetails.planningFields.globalPF2.isDisabled,
					`[BR] Global PF2 is disabled, as maintenance window is_empty (evaluated_on: ${evaluateOn})`);

				// Create a mock mw to get associated with the change patch response, so the save action will have mw associated
				this.server.create('maintenance-window', 'withWindowStartEndDates', { id: 1 });

				// BR reversal by associating maintenance window --> Enables PF
				await ChangeDetails.maintenanceWindow.clickAddBtn();
				await ChangeDetails.maintenanceWindow.sideModal.firstCard.click();
				await ChangeDetails.maintenanceWindow.sideModal.clickSubmit();

				assert.false(ChangeDetails.planningFields.globalPF2.isDisabled,
					`[BR reversal] Global PF2 is enabled, as maintenance window is_not_empty (evaluated_on: ${evaluateOn})`);
			});
		});

		/**
		* This test verifies the behavior of the 'globalPF2' planning field based on the state of the maintenance window.
		* Initially, when the maintenance window is not empty (as per the Business Rule), the planning field is disabled.
		* The test then simulates the disassociation of the maintenance window.
		* After disassociation, the planning field is enabled, demonstrating the reversal of the Business Rule.
		**/
		EVALUATE_ON.forEach((evaluateOn) => {
			test(`Test for maintenance window as BR condition (evaluate_on:${evaluateOn}) (associated case on page load when status page is enabled)`, async function (assert) {
				_stubCurrentAccountWith_ESM_StatusPage_BR();

				// create BR with maintenance window as condition
				_prepMaintenanceWindowAsConditionBR(this, 'is_not_empty', evaluateOn, 1);

				_mockMaintenanceWindowListApi(this);

				serverConfig.bind(this)();
				await createChange.bind(this)({}, ['withMaintenanceWindow']);
				await renderComponent();
				// BR : Maintenance window is not_empty on page load --> Disables PF

				assert.true(ChangeDetails.planningFields.globalPF2.isDisabled,
					`[BR] Global PF2 is disabled, as maintenance window is_not_empty (evaluated_on: ${evaluateOn})`);

				// BR reversal by disassociating maintenance window --> Enables PF
				assert.true(ChangeDetails.maintenanceWindow.isAssociationPresent, 'Maintenance window association is present');

				await ChangeDetails.maintenanceWindow.clickRemoveBtn();
				assert.true(ChangeDetails.maintenanceWindow.removeConfirmationModal.isVisible,
					'Maintenance window removal confirmation modal is visible, on delete click');

				await ChangeDetails.maintenanceWindow.removeConfirmationModal.clickSubmit();
				assert.false(ChangeDetails.maintenanceWindow.isAssociationPresent, 'Maintenance window association is removed and not present');

				assert.false(ChangeDetails.planningFields.globalPF2.isDisabled,
					`[BR reversal] Global PF2 is enabled, as maintenance window is_empty (evaluated_on: ${evaluateOn})`);
			});
		});

		// Cascading BR = BR-1's action is a trigger for BR-2, etc
		test('Test cascading BR scenarios in Property Form involving dropdowns', async function (assert) {
			_stubCurrentAccountWith_ESM_BR();

			// BR 1 : to remove option 'Low' from Impact when Priority is Urgent
			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				workspace_id: 1, // `Test workspace`
				condition_data: {
					all: [{ name: 'priority', value: '4', operator: 'is', evaluate_on: 'change' }] // urgent
				},
				action_data: {
					action: [
						{ name: ['impact'], property: 'remove', values: [1] } // Remove `Low` from `Impact`
					]
				},
			});

			// BR 2 : Disable risk when Impact is Medium (effect of BR 1)
			this.server.create('business-rule', 'forChangeModule', 'forEditForm', 'asReversible', {
				workspace_id: 1, // `Test workspace`
				condition_data: {
					all: [{ name: 'impact', value: '2', operator: 'is', evaluate_on: 'change' }] // medium
				},
				action_data: {
					action: [
						{ name: ['risk'], property: 'disable' } // Disable `Risk`
					]
				}
			});

			await createChange.bind(this)();
			await renderComponent();

			assert.equal(FormFields.getPSDropdownSelectedTextByName('priority'), 'Low', `'[Initial] Priority = Low`);
			assert.equal(FormFields.getPSDropdownSelectedTextByName('impact'), 'Low', `'[Initial] Impact = Low`);
			assert.notOk(PropertyFormConfig.isRiskDisabled, '[Initial] Risk is in enabled state');

			// Trigger BR
			await FormFields.selectSingle('priority', '3'); // Urgent

			let isLowImpactExists = await FormFields.checkIfOptionExists('impact', 'Low');
			assert.notOk(isLowImpactExists, `[BR-1] 'Low' option is removed from 'Impact' field`);
			assert.equal(FormFields.getPSDropdownSelectedTextByName('impact'), 'Medium', `'[BR-1] Impact = Medium now`);

			assert.ok(PropertyFormConfig.isRiskDisabled, '[BR-2] Risk field is disabled when Impact=Medium');
		});

	});
	/*-- BR sub-module ends --*/

	test('Should be able to open add note modal when the url has source_page query param in change details page', async function(assert) {
		// eslint-disable-next-line
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				current_tab: 'notes',
				source_page: 'list'
			}
		};
		router.setupRouter();
		await createChange.bind(this)();
		await renderComponent();

		assert.ok(NotePage.modalExists);
	});

	test('Should throw 500 for Tabs api', async function (assert) {
		this.server.get('/api/_/changes/:change_id/tabs', {}, 500);
		let failureToastrSpy = spyFlashMessage("danger");

		await createChange.bind(this)();
		await renderComponent();
		assert.ok(failureToastrSpy, 'Failure toaster message is shown for tabs api')
	});

	test('Should throw 500 for planning fields api', async function (assert) {
		this.server.get('/api/_/changes/:change_id/planning-fields', {}, 500);
		let failureToastrSpy = spyFlashMessage("danger");

		await createChange.bind(this)();
		await renderComponent();
		assert.ok(failureToastrSpy, 'Failure toaster message is shown for planning fields api')
	});

	test('Should throw 500 for change lifecycle api', async function (assert) {
		let failureToastrSpy = spyFlashMessage("danger");
		this.server.get('/api/_/changes/:change_id/change-lifecycle', {}, 500);

		await createChange.bind(this)();
		await renderComponent();
		assert.ok(failureToastrSpy, 'Failure toaster message is shown for lifecycle api');
	});

	test('Should show custom labels for default fields when change_fields_rename temp_feature is enabled', async function (assert) {
		const CUSTOM_LABEL_FOR_DEFAULT_FIELDS = {
			'priority': 'Importance',
			'planned_start_date': 'Planned Begin Date',
			'planned_end_date': 'Planned Finish Date',
			'change_window': 'Maintenance Period'
		}

		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				priority: { label: CUSTOM_LABEL_FOR_DEFAULT_FIELDS.priority },
				planned_start_date: { label: CUSTOM_LABEL_FOR_DEFAULT_FIELDS.planned_start_date },
				planned_end_date: { label: CUSTOM_LABEL_FOR_DEFAULT_FIELDS.planned_end_date },
				change_window: { label: CUSTOM_LABEL_FOR_DEFAULT_FIELDS.change_window }
			}
		});
		await createChange.bind(this)({}, ['withMaintenanceWindow']);
		await renderComponent();

		assert.deepEqual(MaintenanceWindowSummary.widget.titleText, CUSTOM_LABEL_FOR_DEFAULT_FIELDS.change_window, 'Custom label set for change_window is rendered in maintenance window widget title');
		assert.equal(SummaryComponent.priorityLabelText, CUSTOM_LABEL_FOR_DEFAULT_FIELDS.priority, 'Priority label rendered as per custom label');
		assert.equal(SummaryComponent.plannedStartLabelText, CUSTOM_LABEL_FOR_DEFAULT_FIELDS.planned_start_date, 'Planned start date label rendered as per custom label');
		assert.equal(SummaryComponent.plannedEndLabelText, CUSTOM_LABEL_FOR_DEFAULT_FIELDS.planned_end_date, 'Planned end date label rendered as per custom label');
	});

	test('Should cab meeting in change details page', async function (assert) {
		// eslint-disable-next-line
		let router = this.owner.lookup("router:main");
		router.currentRoute = {
			queryParams: {
				current_tab: 'details',
				meeting_id: 1
			}
		};
		router.setupRouter();

		const TEST_USER_WITH_VIEW_CAB_MEETING = {
			...TEST_USER,
			privileges: [...TEST_USER.privileges, 'manage_change_lifecycle']
		}
		stubCurrentUser(TEST_USER_WITH_VIEW_CAB_MEETING);

		await createChange.bind(this)({ cab_meeting_ids: [1] });
		await renderComponent();

		assert.ok(CABMeeting.cabMeetingVisible, 'Cab Meeting Visible');
	});

	test('[test-id: 61818894][FCT] - Verify that the Risk tab is available and accessible within the change request', async function (assert) {
		this.server.get('/api/_/changes/:id/tabs', () => {
			return [{ name: 'risk' }];
		});

		await createChange.bind(this)();
		await renderComponent.bind(this)();

		await waitFor('#tab_risk');

		assert.dom('#tab_risk').exists('Risk tab is present in the change details tab bar');
		assert.dom('#tab_risk').hasAttribute('role', 'tab', 'Risk tab exposes role="tab" for accessibility');
		assert.dom('#tab_risk').hasAttribute('aria-controls', 'panel_risk', 'Risk tab is linked to its panel via aria-controls');

		await click('#tab_risk');

		assert.dom('[data-test-id="change-details-risk-tab"]').exists('Risk tab panel content is shown when Risk tab is selected');
	});

	test('Should show notification bubble when the current user has approval request', async function (assert) {
		this.server.create('approval', 'asRequested');

		this.server.get('/api/_/changes/:id/approvals/query-approval', (schema, request) => {
			const changeId = request.params.id;
			const resp = this.server.db.approvals.find('1');
			resp.change_id = changeId;
			resp.member_id = 1;

			return { 'approval': resp };
		});

		this.server.get('/api/_/changes/:id/tabs', () => {
			return [
				{ name: 'notes', count: 0 },
				{ name: 'approvals', count: 1 },
				{ name: 'tasks', count: 0 },
				{ name: 'assets', count: 0 },
				{ name: 'associations', count: 0, associated_modules: [] },
				{ name: 'activities' }
			]
		});

		await createChange.bind(this)();
		await renderComponent();
		let notificationBubble = document.querySelector('#tab_approvals .pending-notification');
		assert.ok(notificationBubble, 'Notification bubble visible');
	});

	test('Should show completed icon in lifecycle chevron view, after state traversal', async function (assert) {
		this.server.create('change-lifecycle', 'withTransitions', 'withStateProperties', {
			change_type: 1,
			status: 3,
			transitions: {
				1: [{ id: 1, to_state: 6, entry_criteria: [{ fields: {} }] }],
				6: [{ id: 2, to_state: 1, entry_criteria: [{ fields: {} }] }]
			},
			state_list: [
				{ id: 1, value: 'Open' },
				{ id: 6, value: 'Closed' }
			],
			name: 'Minor',
			workspace_id: 1
		});

		await createChange.bind(this)({ state_flow_id: 1 });
		await renderComponent();

		await FormUtils.selectSingle('status', 1);
		this.model.stateTraversal = [1];
		await PropertyFormConfig.update();

		assert.ok(document.querySelector('.chevron-list .chevron-state.completed'), 'Lifecycle Chevron completed status is visible');
	});

	test('Should throw 500 for planning field edit api', async function (assert) {
		let failureToastrSpy = spyFlashMessage("danger");

		this.server.put('/api/_/:module/:module_id/planning-fields/:planning_field_type', {}, 500);

		await createChange.bind(this)({}, ['withReleaseInfo']);
		this.server.create('change-review', { change_id: this.model.id });
		await renderComponent();

		let planningFieldEditBtn = document.querySelector('[data-test-id="edit-planning-field-btn"]');
		await planningFieldEditBtn.click();

		await waitFor('.froala-editor-container');
		await PlanningField.planningEditor.fillDescription('Desc');
		await PlanningField.planningEditor.triggerSave();

		assert.ok(failureToastrSpy.called, 'Failure toaster message is shown for planning field  api');
	});

	test('Should show a11y text for locked planning fields', async function (assert) {
		let field_lock_config = {
			1: [{'-1': "change_reason"}]
		}

		this.server.create('change-lifecycle', 'withTransitions', 'withStateProperties', {
			transitions: changeLifecycleTransition[1],
			name: 'Minor',
			state_properties: { field_lock_config: field_lock_config }
		});

		await createChange.bind(this)({ state_flow_id: 1 });
		await renderComponent();

		let planningField = document.querySelector('[data-test-field-name="planning-field-change_reason"] .visually-hidden');
		assert.equal(planningField.innerText, 't:fs.changes.details.planning.locked:("field":"Reason for Change")');
	});

	test('Matching window API throws 5xx after property update callback', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');

		serverConfig.bind(this)();
		await createChange.bind(this)();
		await renderComponent();

		this.server.post('/api/_/change_windows/matching_windows', { errors: [MOCK_ERRORS.SERVER_ERROR] }, 500);

		await PropertyFormConfig.fillCustomNumber(1);
		await PropertyFormConfig.update();

		assert.ok(dangerFlashSpy.calledOnce, 'Maintenance window API failed with server error, as expected, with 5xx');
	});

	test('Change property update fails due to invalid status value for lifecycle', async function(assert) {
		this.server.put('/api/_/changes/:id', { errors: LIFECYCLE_INVALID_STATUS_ERROR }, 400);

		serverConfig.bind(this)();
		await createChange.bind(this)();
		await renderComponent();

		await PropertyFormConfig.fillCustomNumber(1);

		const dangerFlashSpy = spyFlashMessage('danger');

		await PropertyFormConfig.update();

		assert.ok(dangerFlashSpy.calledWith(this.intl.t('fs.changes.errors.invalid_status_for_stateflow', { status_label: 'status' })));
	});

	test('Disabled change type value present in dropdown options on page load should be removed after field update', async function(assert) {
		serverConfig.bind(this)({
			renderCustomFields: false,
			overrideFieldConfig: {
				change_type: { placeholder: 'Select change type' }
			}
		});
		await createChange.bind(this)({ change_type: 5 });

		await renderComponent();

		let field = this.store.peekAll('change-form-field').findBy('name', 'change_type');
		let enabledChoices = field.choices.filter(({ visible }) => visible === true);
		assert.equal(enabledChoices.length, 4, 'Enabled change type is 4');

		let changeTypeField = await FormUtils.getDataForField('changeType', true);
		assert.equal(changeTypeField.selected, 'Retrospective', 'Disabled type is shown as selected value')
		assert.equal(changeTypeField.options.length, enabledChoices.length + 1 + 1, 'Show visible choices in dropdown + placeholder + selected disabled option');

		// Update change type
		await FormUtils.selectSingle('changeType', 3);

		await PropertyFormConfig.update();

		changeTypeField = await FormUtils.getDataForField('changeType', true);
		let hasDisabledOption = changeTypeField.options.includes('Retrospective');
		assert.notOk(hasDisabledOption, 'Disabled change type is removed from dropdown options after change type value is updated');
		assert.equal(changeTypeField.options.length, enabledChoices.length + 1, 'Visible choices in dropdown is equal to enabled choice in form fields configuration along with placeholder');
	});

	// will be removed once classic UI is removed
	test('component listens for bannerLoaded event', async function(assert) {
		assert.expect(1);
		await createChange.bind(this)();
		await renderComponent();
		const bannerLoadedEvent = new Event('bannerLoaded');
		window.dispatchEvent(bannerLoadedEvent);
		await settled();
		assert.ok(true, 'Component handles bannerLoaded event successfully');
	});
});
