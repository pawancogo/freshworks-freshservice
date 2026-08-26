import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, getContext, click, find, settled } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';
import { setupIntl, t } from 'ember-intl/test-support';

import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import changeWindowPageObject from 'freshservice/tests/pages/components/module-changes/details/maintenance-window';

import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';
import { getStatusPageWithComponents } from 'freshservice/tests/integration/helpers/status-page/index'
import TimeUtil from 'freshservice/utils/time-util';

function overrideArguments(optionsToOverride) {
	const context = getContext();
	if(optionsToOverride) {
		setProperties(context, optionsToOverride);
	}
}

const TEST_ACCOUNT = {
	features: ['status_page'],
	isAMSEnabledWorkspace() {
		return true;
	}
};

const TEST_USER = {
	scoped_privileges: {
		0: [
			'upsert_status_page_maintenances',
			'delete_status_page_maintenances'
		], 1: [], 2: [], 3: []
	},
	privileges: [
		'upsert_status_page_maintenances',
		'delete_status_page_maintenances',
	],
}

module('Integration | Component | module-changes/details/maintenance-window-summary', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupIntl(hooks);

	hooks.beforeEach(async function() {
		this.fetch = this.owner.lookup('service:fetch');
		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');
		this.changesService = this.owner.lookup('service:changes');
		this.moduleFields = this.owner.lookup('service:module-fields');
		this.flashMessages = this.owner.lookup('service:flash-messages');
		this.store = this.owner.lookup('service:store');

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.server.createList('maintenance-window', 10, 'withWindowStartEndDates');
		const changeServerData = this.server.create('change', 'withRequester', 'withMaintenanceWindow', { impact: 1, custom_fields: { custom_text: 'abcd' } });
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		const statusPage = await getStatusPageWithComponents(this);

		// Stub the API call to fetch matching windows
		this.server.post('/api/_/change_windows/matching_windows', () => {
			const allChangeWindows = this.server.db.maintenanceWindows;
			return { change_windows: allChangeWindows }
		});

		this.updateCurrentEntity = () => {
			set(this, 'currentEntity', this.model.toJSON());
		};
		this.updateMatchingWindows = ( updatedWindows ) => {
			set(this, 'matchingWindows', updatedWindows)
		};
		this.maintenanceLoadFailure = () => {};

		set(this, 'model', changeModel);

		this.updateCurrentEntity();

		setProperties(this, {
			editPermission: true,
			moduleConfig: MODULE_CONFIG,
			matchingWindows: [],
			isCompletedItem: false,
			isInvalidEntity: false,
			statusPage: statusPage,
			summaryFieldLabels: {
				change_window: this.intl.t('fs.common.planned_start_date')
			},
		});
	});

	hooks.after(function() {
		this.owner.unregister('service:module-fields');
		this.owner.destroy('service:module-fields');
		this.owner.destroy('service:store');
	});

	const renderComponent = async function (overrideOptions = null) {
		overrideArguments(overrideOptions);

		let _this = getContext();
		await _this.moduleFields.fetchModuleFields.perform('change');

		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::Details::MaintenanceWindowSummary
				@model                      = {{this.model}}
				@hasStatusPageFeature   		= {{this.hasStatusPageFeature}}
				@editPermission             = {{this.editPermission}}
				@moduleConfig               = {{this.moduleConfig}}
				@matchingWindows            = {{this.matchingWindows}}
				@currentEntity              = {{this.currentEntity}}
				@isCompletedItem            = {{this.isCompletedItem}}
				@isInvalidEntity            = {{this.isInvalidEntity}}
				@summaryFieldLabels         = {{this.summaryFieldLabels}}
				@statusPage					= {{this.statusPage}}
				@updateCurrentEntity        = {{this.updateCurrentEntity}}
				@updateMatchingWindows      = {{this.updateMatchingWindows}}
				@maintenanceLoadFailure     = {{this.maintenanceLoadFailure}}
			/>
		`);
	};

	test('it should render all change maintenance window details and actions when have privilege', async function(assert) {
		await renderComponent();

		const startTime = TimeUtil.formatDate(this.model.maintenanceWindow.startTime, this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'], this.moment);
		const endTime = TimeUtil.formatDate(this.model.maintenanceWindow.endTime, this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'], this.moment);
		const expectedDurationText = this.intl.t('fs.common.duration', { start_time: startTime, end_time: endTime });

		assert.ok(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is rendered');
		assert.ok(changeWindowPageObject.removeMaintenanceWindowBtnExists, 'Remove maintenance window button is rendered');
		assert.ok(changeWindowPageObject.viewMaintenanceWindowBtnExists, 'View maintenance window button is rendered');
		assert.ok(changeWindowPageObject.maintenanceWindowDurationExists, 'Maintenance window duration is rendered');
		assert.strictEqual(changeWindowPageObject.changeWindowDurationText, expectedDurationText, 'Maintenance window duration value is correct');
		assert.ok(changeWindowPageObject.editMaintenanceWindowBtnExists, 'Edit maintenance window button is rendered');
	});

	test('it should not render any change maintenance window actions when no privilege', async function(assert) {
		await renderComponent({ editPermission: false });

		assert.ok(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is rendered');
		assert.notOk(changeWindowPageObject.removeMaintenanceWindowBtnExists, 'Remove maintenance window button is not rendered');
		assert.ok(changeWindowPageObject.viewMaintenanceWindowBtnExists, 'View maintenance window button is rendered');
		assert.notOk(changeWindowPageObject.editMaintenanceWindowBtnExists, 'Edit maintenance window button is not rendered');
	});

	test('it should add maintenance window when no maintenance window', async function(assert) {
		set(this, 'currentEntity.changeWindowId', null);
		await renderComponent();

		assert.notOk(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is not rendered as there is no maintenance window');
		assert.ok(changeWindowPageObject.addMaintenanceWindowBtnExists, 'Add maintenance window button is rendered');
	});

	test('it should not allow add maintenance window when no privilege', async function(assert) {
		set(this, 'currentEntity.changeWindowId', null);
		await renderComponent({ editPermission: false });

		assert.notOk(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is not rendered as there is no maintenance window');
		assert.notOk(changeWindowPageObject.addMaintenanceWindowBtnExists, 'Add maintenance window button is not rendered');
	});

	test('it should not render any change maintenance window actions when change is completed', async function(assert) {
		await renderComponent({ isCompletedItem: true });

		assert.ok(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is rendered');
		assert.notOk(changeWindowPageObject.removeMaintenanceWindowBtnExists, 'Remove maintenance window button is not rendered');
		assert.ok(changeWindowPageObject.viewMaintenanceWindowBtnExists, 'View maintenance window button is rendered');
		assert.notOk(changeWindowPageObject.editMaintenanceWindowBtnExists, 'Edit maintenance window button is not rendered');
	});

	test('it should not allow add maintenance window when change is completed', async function(assert) {
		set(this, 'currentEntity.changeWindowId', null);
		await renderComponent({ isCompletedItem: true });

		assert.notOk(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is not rendered as there is no maintenance window');
		assert.notOk(changeWindowPageObject.addMaintenanceWindowBtnExists, 'Add maintenance window button is not rendered');
	});

	test('it should not render any change maintenance window actions when change is deleted', async function(assert) {
		await renderComponent({ isInvalidEntity: true });

		assert.ok(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is rendered');
		assert.notOk(changeWindowPageObject.removeMaintenanceWindowBtnExists, 'Remove maintenance window button is not rendered');
		assert.ok(changeWindowPageObject.viewMaintenanceWindowBtnExists, 'View maintenance window button is rendered');
		assert.notOk(changeWindowPageObject.editMaintenanceWindowBtnExists, 'Edit maintenance window button is not rendered');
	});

	test('it should not allow add maintenance window when change is deleted', async function(assert) {
		set(this, 'currentEntity.changeWindowId', null);
		await renderComponent({ isInvalidEntity: true });

		assert.notOk(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is not rendered as there is no maintenance window');
		assert.notOk(changeWindowPageObject.addMaintenanceWindowBtnExists, 'Add maintenance window button is not rendered');
	});

	test('it should render change maintenance window mismatch info when window is no longer applicable for change info', async function(assert) {
		this.server.post('/api/_/change_windows/matching_windows', () => {
			return{ change_windows: [] }
		});

		await renderComponent();

		assert.ok(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is rendered');
		assert.ok(changeWindowPageObject.changeWindowMismatchExists, 'Change maintenance window mismatch is rendered');
	});

	test('it should not render change maintenance window mismatch info when window is applicable for change info', async function(assert) {
		await renderComponent();

		assert.ok(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is rendered');
		assert.notOk(changeWindowPageObject.changeWindowMismatchExists, 'Change maintenance window mismatch is not rendered');
	});

	test('should test crud operations on maintenance window', async function(assert) {
		assert.expect(27);
		const changeWithoutWindowServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', { impact: 1, custom_fields: { 'custom_text': 'abcd' } });
		const changeWithoutWindowModel = await this.store.findRecord('change', changeWithoutWindowServerData.id, { include: 'requester' });

		this.dirtyRetainedAssertCb = (asrt, action) => {
			asrt.strictEqual(this.model.impact, 2, `Change model default field dirty state is retained after ${action} action`);
			asrt.strictEqual(this.model.customFields.custom_text, 'text', `Change model custom field dirty state is retained ${action} action`);
		}

		const currentChangeWithoutWindow = changeWithoutWindowModel.toJSON();

		await renderComponent({ model: changeWithoutWindowModel, currentEntity: currentChangeWithoutWindow, statusPageLoading: false });

		assert.ok(this.matchingWindows.length > 1, 'Minimum two maintenance windows are setup');

		set(this.model, 'impact', 2);
		set(this.model.customFields, 'custom_text', 'text');

		assert.ok(changeWindowPageObject.addMaintenanceWindowBtnExists, 'Add maintenance window button is rendered as there in no maintenance window');

		// Create start
		await changeWindowPageObject.clickAddMaintenanceWindow();

		// first index chosen
		const firstWindowIndex = 0;

		assert.ok(changeWindowPageObject.associateChangeListExists, 'List of maintenance windows is rendered');
		const selectedWindow = this.matchingWindows[firstWindowIndex];

		const firstWindowOption = await find(`${changeWindowPageObject.SELECTORS.CHANGE_WINDOW_OPTION}:nth-child(${firstWindowIndex + 1}) input`);

		await click(firstWindowOption);

		window.keyboardUser = true;
		await changeWindowPageObject.clickAssociateChangeWindow();

		assert.notOk(changeWindowPageObject.associateChangeModalExists, 'Modal is closed after association');

		this.dirtyRetainedAssertCb(assert, 'add');

		assert.ok(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is rendered');
		assert.notOk(changeWindowPageObject.addMaintenanceWindowBtnExists, 'Add maintenance window button is not rendered');
		assert.equal(+this.currentEntity.changeWindowId, +selectedWindow.id, 'Maintenance window is associated with change');

		const removeMwBtn = find(changeWindowPageObject.SELECTORS.REMOVE_CHANGE_WINDOW);

		assert.equal(document.activeElement, removeMwBtn, 'Focus is on remove maintenance window button after adding maintenance window');

		window.keyboardUser = false;
		// Create end

		// Read Start
		const viewChangeWindowURL = `/itil/maintenance_windows/${selectedWindow.id}`;

		assert.ok(changeWindowPageObject.changeWindowViewUrl.includes(viewChangeWindowURL), 'View maintenance window URL is correct');
		// Read End

		// Update Start
		window.keyboardUser = true;

		await changeWindowPageObject.clickEditMaintenanceWindow();

		assert.ok(firstWindowOption.checked, 'Selected maintenance window is checked in the list on edit modal open');

		assert.ok(changeWindowPageObject.associateBtnDisabled, 'Associate button is disabled when no change window is not updated');

		const nextWindowIndex = 1;

		const updatedWindow = this.matchingWindows[nextWindowIndex];

		const nextWindowOption = await find(`${changeWindowPageObject.SELECTORS.CHANGE_WINDOW_OPTION}:nth-child(${nextWindowIndex + 1}) input`);

		await click(nextWindowOption);

		assert.notOk(changeWindowPageObject.associateBtnDisabled, 'Associate button is enabled when change window is modified to next option');

		await changeWindowPageObject.clickAssociateChangeWindow();

		assert.notOk(changeWindowPageObject.associateChangeModalExists, 'Modal is closed after editing');

		assert.equal(+this.currentEntity.changeWindowId, +updatedWindow.id, 'Maintenance window is updated with the new window');

		assert.equal(document.activeElement, removeMwBtn, 'Focus is on remove maintenance window button after updating maintenance window');
		window.keyboardUser = false;

		await changeWindowPageObject.clickEditMaintenanceWindow();

		assert.ok(nextWindowOption.checked, 'Selected maintenance window is checked in the list on edit modal open');

		const prevWindowOption = await find(`${changeWindowPageObject.SELECTORS.CHANGE_WINDOW_OPTION}:nth-child(${firstWindowIndex + 1}) input`);
		await click(prevWindowOption);

		assert.notOk(changeWindowPageObject.associateBtnDisabled, 'Associate button is enabled when change window is modified to previous option');

		await changeWindowPageObject.clickCancelAssociateWindow();

		assert.equal(+this.currentEntity.changeWindowId, +updatedWindow.id, 'Maintenance window is not updated with the new window as cancel is clicked');

		this.dirtyRetainedAssertCb(assert, 'update');

		// Update End

		// Delete Start
		await changeWindowPageObject.clickRemoveMaintenanceWindow();
		await changeWindowPageObject.clickConfirmRemoveMaintenanceWindow();

		assert.equal(this.currentEntity.changeWindowId, null, 'Maintenance window is removed from change');
		assert.notOk(changeWindowPageObject.maintenanceWindowExists, 'Maintenance window summary is not rendered as there is no maintenance window');
		assert.ok(changeWindowPageObject.addMaintenanceWindowBtnExists, 'Add maintenance window button is rendered');

		this.dirtyRetainedAssertCb(assert, 'delete');

		// Delete End
	});

	test('should allow change_fields_rename feature to rename change window field', async function(assert) {
		await renderComponent({ summaryFieldLabels: { change_window: 'Continuity Window' } });

		assert.equal(changeWindowPageObject.changeWindowTitleText, this.intl.t("fs.changes.maintenance_window.title", { change_window: this.summaryFieldLabels.change_window }), 'Change window field is renamed and the same should be applied mismatch text, mismatch more info text and add maintenance button text as well');
	});

	test('should show error flash message when maintenance window clear action fails', async function(assert) {
		this.server.patch('/api/_/changes/:id', {}, 403);

		const errorFlash = spyFlashMessage('danger');

		await renderComponent();

		await changeWindowPageObject.clickRemoveMaintenanceWindow();
		await changeWindowPageObject.clickConfirmRemoveMaintenanceWindow();

		assert.ok(errorFlash.calledOnce, 'Error flash message is shown');
	});

	test('should show and hide respective fields in maintenance window summary based on hasStatusPageFeature', async function(assert) {
		await renderComponent({ hasStatusPageFeature: true });

		assert.notOk(changeWindowPageObject.maintenanceWindowLabelExists, 'Maintenance window label is not rendered');

		await changeWindowPageObject.clickRemoveMaintenanceWindow();
		await changeWindowPageObject.clickConfirmRemoveMaintenanceWindow();

		await settled();

		assert.ok(changeWindowPageObject.smAssociateMsgExists, 'SM widgets associate message is rendered when no maintenance window is associated');
	});

	test('should validate maintenance window associate message and show/hide of associate button with respect to privileges', async function (assert) {
		await renderComponent({ hasStatusPageFeature: true });
		assert.ok(changeWindowPageObject.removeMaintenanceWindowBtnExists, 'Remove maintenance window button is rendered');

		// When the user does not have edit permission
		await renderComponent({ hasStatusPageFeature: true, editPermission: false });
		assert.equal(changeWindowPageObject.smAssociateMsgText, t('fs.changes.maintenance_window.no_mw_associate_message'), 'Maintenance window associate message matches the expected message');
		assert.notOk(changeWindowPageObject.removeMaintenanceWindowBtnExists, 'Remove maintenance window button is not rendered');

	});

	test('when a keyboard user removes maintenance window it should focus on add maintenance window button', async function(assert) {
		await renderComponent();

		window.keyboardUser = true;

		await changeWindowPageObject.clickRemoveMaintenanceWindow();
		await changeWindowPageObject.clickConfirmRemoveMaintenanceWindow();

		const addMwBtn = find(changeWindowPageObject.SELECTORS.ADD_CHANGE_WINDOW);

		window.keyboardUser = false;

		assert.equal(document.activeElement, addMwBtn,'Focus is on add maintenance window button after removing maintenance window');
	});

	test('Should ensure the Alert suppression toggle is not displayed in the maintenance window section', async function (assert) {
		await renderComponent();
		assert.notOk(changeWindowPageObject.alertSuppressionToggle.exists, 'Alert suppression toggle is not rendered in maintenance window section');
	});
	
	test('should show empty message when user has wrong privileges', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			...TEST_USER,
			scoped_privileges: { 0: ['manage_change_status_page_maintenances'] },
		});
		// When the user does not have edit permission
		await renderComponent({
			hasStatusPageFeature: true,
			editPermission: false,
		});
		assert.equal(
			changeWindowPageObject.smAssociateMsgText,
			t('fs.changes.maintenance_window.no_mw_associate_message'),
			'Maintenance window associate message matches the expected message'
		);
	});

	test('should not show empty message when user has privileges', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
		});
		stubCurrentUser({
			...TEST_USER,
			scoped_privileges: {
				0: [
					'upsert_change_status_page_maintenances',
				],
			},
		});
		// When the user does not have edit permission
		await renderComponent({
			hasStatusPageFeature: true,
			editPermission: false,
		});
		assert.notEqual(
			changeWindowPageObject.smAssociateMsgText,
			t('fs.changes.maintenance_window.no_mw_associate_message'),
			'Maintenance window associate message matches the expected message'
		);
	});
});
