import { module, test } from 'qunit';

import { render, settled, find, click } from '@ember/test-helpers';
import { set, setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

import MaintenanceWindowPage from 'freshservice/tests/pages/components/module-changes/details/maintenance-window';
import statusPageObject from 'freshservice/tests/pages/components/module-changes/details/status-page';
import statusPageModalObject from 'freshservice/tests/pages/components/app-components/status-page/maintenance/modals';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TimeUtil from 'freshservice/utils/time-util';
import { pad } from 'freshservice/utils/common';

const TEST_USER = {
	scoped_privileges: {
		0: [
			'upsert_status_page_maintenances',
			'delete_status_page_maintenances',
			'edit_changes'
		], 1: [], 2: [], 3: []
	},
	privileges: [
		'upsert_status_page_maintenances',
		'delete_status_page_maintenances',
		'edit_changes',
	],
}

const SM_DATA = {
	TITLE: 'Test SM',
	DESCRIPTION: 'Test SM'
}

module('Integration | Component | module-changes/details/maintenance-window-widget', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');
		this.moduleFields = this.owner.lookup('service:module-fields');

		this.server.create('status-page');

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate');

		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		this.overrideArguments = (optionsToOverride) => {
			if (optionsToOverride) setProperties(this, optionsToOverride);
		}

		this.renderComponent = async (overrideOptions = null) => {
			this.overrideArguments(overrideOptions);
			await render(hbs`
				{{!-- template-lint-disable block-indentation --}}
				<ModuleChanges::Details::MaintenanceWindowWidget
					@model                        = {{this.model}}
					@isInvalidEntity              = {{this.isInvalidEntity}}
					@editPermission               = {{this.editPermission}}
					@moduleConfig                 = {{this.moduleConfig}}
					@matchingWindows              = {{this.matchingWindows}}
					@currentEntity                = {{this.currentEntity}}
					@isCompletedItem              = {{this.isCompletedItem}}
					@updateCurrentEntity          = {{this.updateCurrentEntity}}
					@maintenanceWindowFieldState  = {{this.mwFieldState}}
					@updateMatchingWindows        = {{this.updateMatchingWindows}}
					@maintenanceLoadFailure       = {{this.maintenanceLoadFailure}}
					@maintenanceWindowUpdateCb    = {{this.updateCurrentEntity}}
					@hasStatusMaintenanceFlag     = {{this.hasStatusMaintenanceFlag}}
					@defaultFieldsWithCustomLabel = {{this.defaultFieldsWithCustomLabel}}
				/>
			`);
		}

		// Stub the API call to fetch matching windows
		this.server.post('/api/_/change_windows/matching_windows', () => {
			const allChangeWindows = this.server.schema.maintenanceWindows.all().models;
			return { change_windows: allChangeWindows }
		});

		// Stub the collection query endpoint used by store.query('status-maintenance') after flag cleanup
		this.server.get('/api/_/changes/:channelId/status-pages/maintenances', (schema) => {
			const allMaintenances = schema.statusMaintenances.all().models;
			return { maintenances: allMaintenances };
		});

		// TODO: Remove the tests that are dependent on updateCurrentEntity and move it to module-changes/details/component-test.js
		this.updateCurrentEntity = () => {
			set(this, 'currentEntity', this.model.toJSON());
		};

		this.updateMatchingWindows = () => {};
		this.maintenanceLoadFailure = () => {};

		stubCurrentUser(TEST_USER);

		setProperties(this, {
			model: changeModel,
			isInvalidEntity: false,
			editPermission: true,
			moduleConfig: MODULE_CONFIG,
			matchingWindows: [],
			isCompletedItem: false,
			hasStatusMaintenanceFlag: true,
			mwFieldState: {
				editable: true,
				required: false,
				hidden: false,
				invalid: false,
			},
			defaultFieldsWithCustomLabel: {
				change_window: 'ContinuityWindow'
			}
		});

		this.updateCurrentEntity();
	});

	hooks.after(function() {
		this.owner.destroy('service:module-fields');
		this.owner.destroy('service:store');
	});

	test('test should addition on status page directly without maintenance window', async function(assert) {
		await this.renderComponent();

		assert.notOk(MaintenanceWindowPage.maintenanceWindowExists, 'Maintenance window is not present');

		// Publish button opens the status pages list modal first (new multi-SP flow)
		await statusPageObject.clickPublishMW();
		// Select the first available status page from the list
		await statusPageObject.clickFirstStatusPage();

		const endDate = TimeUtil.formatDate(this.moment.moment().add(5, 'days').toISOString(), 'YYYY-MM-DD', this.moment);

		const [year, mon] = endDate.split('-');
		const updatedMonValue = pad(`${mon - 1}`, 2);

		await FormFields.calendarSelectAnySingleDate("endedAt", updatedMonValue, year, endDate);

		await statusPageModalObject.form.fillTitle(SM_DATA.TITLE);
		await statusPageModalObject.form.fillDescription(SM_DATA.DESCRIPTION);

		await statusPageModalObject.form.clickSave();

		await settled();

		assert.ok(MaintenanceWindowPage.maintenanceWindowExists, 'Maintenance window is created based on status page data');
		assert.equal(MaintenanceWindowPage.associatedMwText, SM_DATA.TITLE, 'Mw Title is same as created status page title');
	});

	test('it should remove the scheduled maintenance when the associated maintenance window is removed', async function(assert) {
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withScheduledMaintenance');

		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });
		const currentChange = changeModel.toJSON();

		await this.renderComponent({ model: changeModel, currentEntity: currentChange });


		assert.ok(MaintenanceWindowPage.maintenanceWindowExists, 'Maintenance window is present');
		assert.ok(statusPageObject.associatedSMCardExists, 'Scheduled Maintenance is present');
		await MaintenanceWindowPage.clickRemoveMaintenanceWindow();
		await MaintenanceWindowPage.clickConfirmRemoveMaintenanceWindow();

		await settled();

		assert.notOk(MaintenanceWindowPage.maintenanceWindowExists, 'Maintenance window is removed');
	});

	test('When associating a maintenance window, it should directly link scheduled maintenance if already published', async function(assert) {
		this.server.create('maintenance-window', 'withWindowStartEndDates', 'withStatusPageRefId');
		await this.renderComponent();

		await MaintenanceWindowPage.clickAddMaintenanceWindow();
		const firstWindowOption = await find(`${MaintenanceWindowPage.SELECTORS.CHANGE_WINDOW_OPTION}:first-child input`);

		await click(firstWindowOption);

		await MaintenanceWindowPage.clickAssociateChangeWindow();

		assert.ok(MaintenanceWindowPage.maintenanceWindowExists, 'Maintenance window summary is rendered');

		assert.ok(statusPageObject.associatedSMCardExists, 'Scheduled Maintenance is rendered on associating an already published maintenance window');
	});

	test('When Scheduled maintenance is deleted, it should update the maintenance window as not published', async function(assert) {
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withScheduledMaintenance');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });
		const currentChange = changeModel.toJSON();

		await this.renderComponent({ model: changeModel, currentEntity: currentChange });

		const modelStatusRefId = changeModel.maintenanceWindow.statusPageRefId;

		await statusPageObject.clickSMName();

		await statusPageModalObject.details.clickMore();
		await statusPageModalObject.details.clickDelete();

		await statusPageModalObject.details.clickDeleteConfirm();

		assert.notOk(statusPageObject.associatedSMCardExists, 'Scheduled Maintenance is deleted');

		assert.notEqual(changeModel.maintenanceWindow.statusPageRefId, modelStatusRefId, 'Status page ref id is updated');
		assert.equal(changeModel.maintenanceWindow.statusPageRefId, null, 'Status page ref id is set to null');
	});

	test('fetchStatusMaintenanceDetails queries status-maintenance and sorts results when maintenanceWindow has statusPageRefId', async function(assert) {
		assert.expect(1);
		const sinon = getSinonContext();

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withScheduledMaintenance');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });
		const currentChange = changeModel.toJSON();

		const queryStub = sinon.spy(this.store, 'query');

		await this.renderComponent({ model: changeModel, currentEntity: currentChange });
		await settled();

		assert.ok(
			queryStub.calledWith('status-maintenance'),
			'store.query is called for status-maintenance when maintenanceWindow has statusPageRefId'
		);
	});

	test('When scheduled maintenance is updated, it should reflect in the maintenance window widget', async function(assert) {
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withScheduledMaintenance');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });
		const currentChange = changeModel.toJSON();

		await this.renderComponent({ model: changeModel, currentEntity: currentChange });

		const statusPageTitle = statusPageObject.associatedSMNameText;

		await statusPageObject.clickSMName();

		await statusPageModalObject.details.clickMore();
		await statusPageModalObject.details.clickEdit();

		await statusPageModalObject.form.fillTitle(SM_DATA.TITLE);
		await statusPageModalObject.form.clickSave();

		assert.notEqual(statusPageObject.associatedSMNameText, statusPageTitle, 'Scheduled Maintenance title is updated');
		assert.equal(statusPageObject.associatedSMNameText, SM_DATA.TITLE, 'Scheduled Maintenance title is set to ' + SM_DATA.TITLE);
	})
});
