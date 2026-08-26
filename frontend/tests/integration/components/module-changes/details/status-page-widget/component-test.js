import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';

import { render, getContext, settled } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { A } from '@ember/array';
import { setupIntl, t } from 'ember-intl/test-support';

import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import statusPageObject from 'freshservice/tests/pages/components/module-changes/details/status-page';
import statusPageModalObject from 'freshservice/tests/pages/components/app-components/status-page/maintenance/modals';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import TimeUtil from 'freshservice/utils/time-util';
import { pad } from 'freshservice/utils/common';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';


function overrideArguments(optionsToOverride) {
	const context = getContext();
	if (optionsToOverride) {
		setProperties(context, optionsToOverride);
	}
}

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

const USER_WITHOUT_PRIVILEGES = {
	scoped_privileges: { 0: [], 1: [], 2: [], 3:[] },
	privileges: []
}

module('Integration | Component | module-changes/details/status-page-widget', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);
	setupIntl(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');

		this.server.get('/api/_/bootstrap/agents_groups', () => {
			return { agents: [], groups: [] };
		})

		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:date-time-formats');

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withScheduledMaintenance');

		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		const statusPageServerData = this.server.create('status-page');
		const statusPageModel = await this.store.findRecord('status-page', statusPageServerData.id);

		const statusMaintenance = await this.store.findRecord('status-maintenance',
			changeModel.maintenanceWindow.statusPageRefId,
			{
				adapterOptions: {
					page_id: statusPageModel.id,
					channel_name: 'changes',
					channel_id: changeModel.id
				}
			});

		const noOp = () => {}

		const mwFieldState = {
			editable: true,
		}

		stubCurrentUser(TEST_USER);

		// Stub fetchStatusMaintenanceDetails task (passed from parent MaintenanceWindowWidget)
		this.fetchStatusMaintenanceDetails = {
			perform: () => Promise.resolve(),
			lastPerformed: { isRunning: false }
		};

		setProperties(this, {
			model: changeModel,
			statusPages: A([statusPageModel]),
			statusMaintenances: A([statusMaintenance]),
			onSMChange: noOp,
			afterMwUpdate: noOp,
			mwFieldState,
			summaryFieldLabels: {},
			permissions: {
				canEdit: true,
				canView: true,
				canCreate: true
			}
		});
	});

	hooks.after(function() {
		this.owner.destroy('service:store');
	});

	const renderComponent = async function(overrideOptions = null) {
		overrideArguments(overrideOptions);

		await render(hbs`
			{{!-- template-lint-disable block-indentation --}}
			<ModuleChanges::Details::StatusPageWidget
				@model                = {{this.model}}
				@statusPages          = {{this.statusPages}}
				@maintenanceWindow    = {{this.model.maintenanceWindow}}
				@statusMaintenances   = {{this.statusMaintenances}}
				@onSMChange           = {{this.onSMChange}}
				@afterMwUpdate        = {{this.afterMwUpdate}}
				@mwFieldState         = {{this.mwFieldState}}
				@summaryFieldLabels   = {{this.summaryFieldLabels}}
				@permissions          = {{this.permissions}}
				@fetchStatusMaintenanceDetails={{this.fetchStatusMaintenanceDetails}}
			/>
		`);
	}

	test('should test creation of status maintenance works', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const exceptedSuccessText = this.intl.t('fs.status_page.schedule_maintenance.form.maintenance_published_successfully', { "maintenanceWindowLabel": this.summaryFieldLabels.change_window });

		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		await renderComponent({
			model: changeModel,
			statusMaintenances: A([])
		});

		assert.ok(statusPageObject.widgetExists, 'Status page widget exists');
		assert.ok(statusPageObject.widgetTitleExists, 'Status page widget title exists');

		assert.notOk(statusPageObject.associatedSMCardExists, 'Associated SM card does not exist since SM is not present');

		assert.ok(statusPageObject.publishMsgExists, 'Publish message exists');
		assert.ok(statusPageObject.publishMWBtnExists, 'Publish mw btn exists');

		// Publish button opens status pages list modal first (multi-SP flow)
		await statusPageObject.clickPublishMW();
		// Select the first available status page from the list
		await statusPageObject.clickFirstStatusPage();

		assert.ok(statusPageModalObject.form.isOpen, 'Status Maintenance Creation Form is open');

		await statusPageModalObject.form.fillTitle('Test SM');
		await statusPageModalObject.form.fillDescription('Test SM');

		const endDate = TimeUtil.formatDate(this.model.maintenanceWindow.endTime, 'YYYY-MM-DD', this.moment);

		const [year, mon] = endDate.split('-');
		const updatedMonValue = pad(`${mon - 1}`, 2);

		await FormFields.calendarSelectAnySingleDate("endedAt", updatedMonValue, year, endDate);

		await statusPageModalObject.form.clickSave();

		assert.ok(successFlash.calledOnceWithExactly(exceptedSuccessText), 'Creation Success Flash message shown');

		assert.notOk(statusPageModalObject.form.isOpen, 'Status Maintenance Creation Form is closed');
	});

	test('Should test all visible elements are shown when status maintenance is present', async function(assert) {
		await renderComponent();

		assert.ok(statusPageObject.widgetExists, 'Status page widget exists');

		assert.ok(statusPageObject.associatedSMCardExists, 'Associated SM card exists since SM is present');
		assert.ok(statusPageObject.associatedSMDisplayId, 'Associated SM display id exists');
		assert.ok(statusPageObject.associatedSMStatus, 'Associated SM status exists');
		assert.ok(statusPageObject.associatedSMName, 'Associated SM name exists');
		assert.ok(statusPageObject.associatedSMPublishInfo, 'Associated SM publish info exists');
		assert.ok(statusPageObject.postUpdateBtnExists, 'Post update btn exists');

		await statusPageObject.clickSMName();

		assert.ok(statusPageModalObject.details.isOpen, 'Status Maintenance Details Modal is open');
	});

	test('should be able to edit status maintenance', async function(assert) {
		await renderComponent();

		const successFlash = spyFlashMessage('success');
		const exceptedSuccessText = this.intl.t('fs.status_page.schedule_maintenance.form.maintenance_updated_successfully', { "maintenanceWindowLabel": this.summaryFieldLabels.change_window });
		const updatedTitle = 'Test SM';

		const smName = statusPageObject.associatedSMNameText;
		const smPublishedInfoText = statusPageObject.associatedSMPublishInfoText;

		const publishedText = this.intl.t('fs.common.published_on');
		const updatedText = this.intl.t('fs.common.updated_on');

		assert.ok(smPublishedInfoText.includes(publishedText), 'SM is in published state');

		await statusPageObject.clickSMName();

		await statusPageModalObject.details.clickMore();
		await statusPageModalObject.details.clickEdit();

		assert.ok(statusPageModalObject.form.isOpen, 'Status Maintenance Edit Form is open');

		await statusPageModalObject.form.fillTitle(updatedTitle);
		await statusPageModalObject.form.fillDescription(updatedTitle);

		await statusPageModalObject.form.clickSave();

		await settled();

		assert.ok(successFlash.calledOnceWithExactly(exceptedSuccessText), 'Edit Success Flash message shown');

		assert.notOk(statusPageModalObject.form.isOpen, 'Status Maintenance Edit Form is closed');

		assert.notEqual(statusPageObject.associatedSMNameText, smName, 'SM name is updated successfully');
		assert.equal(statusPageObject.associatedSMNameText, updatedTitle, 'SM name is reflecting in the widget');

		assert.ok(statusPageObject.associatedSMPublishInfoText.includes(updatedText), 'SM is in updated state');
	});

	test('should be able to delete status maintenance', async function(assert) {
		await renderComponent();

		const successFlash = spyFlashMessage('success');
		const exceptedSuccessText = this.intl.t('fs.status_page.schedule_maintenance.delete.success');

		await statusPageObject.clickSMName();

		await statusPageModalObject.details.clickMore();
		await statusPageModalObject.details.clickDelete();

		await statusPageModalObject.details.clickDeleteConfirm();

		await settled();

		assert.ok(successFlash.calledOnceWithExactly(exceptedSuccessText), 'Delete Success Flash message shown');

		assert.notOk(statusPageModalObject.details.isOpen, 'Status Maintenance Details Modal is closed');
	});

	test('should be able to post update to status maintenance', async function(assert) {
		this.server.isAllStatusUpdates = true;
		await renderComponent();

		const successFlash = spyFlashMessage('success');
		const exceptedSuccessText = this.intl.t('fs.status_page.tickets.widget.update.new_update_success');

		await statusPageObject.clickSMName();

		assert.notOk(statusPageModalObject.details.updateListLiExists, 'No updates present');

		await statusPageModalObject.details.clickCloseModal();

		// Post update opens the disruption list modal first, then user selects a disruption
		await statusPageObject.clickPostUpdateBtn();
		await statusPageObject.clickFirstDisruptionInList();

		assert.ok(statusPageModalObject.postUpdate.isOpen, 'Status Maintenance Post Update Form is open');

		await statusPageModalObject.postUpdate.fillMessage('Test Update');

		await statusPageModalObject.postUpdate.clickSubmit();

		await settled();

		assert.ok(successFlash.calledOnceWithExactly(exceptedSuccessText), 'Post Update Success Flash message shown');

		await statusPageObject.clickSMName();

		assert.ok(statusPageModalObject.details.updateListLiExists, 'Update is created and listed in the details modal');

		await statusPageModalObject.details.clickCloseModal();

		await statusPageObject.clickPostUpdateBtn();
		await statusPageObject.clickFirstDisruptionInList();
		assert.ok(statusPageModalObject.postUpdate.isOpen, 'Status Maintenance Post Update Form is open');
		await statusPageModalObject.postUpdate.clickCancel();
		assert.notOk(statusPageModalObject.postUpdate.isOpen, 'Status Maintenance Post Update Form is closed on cancel click');
	});

	test('should not show any action triggers of associated status maintenance, when the user does not have privileges', async function(assert) {
		stubCurrentUser(USER_WITHOUT_PRIVILEGES);

		await renderComponent();

		assert.ok(statusPageObject.widgetExists, 'Status page widget exists');
		assert.ok(statusPageObject.widgetTitleExists, 'Status page widget title exists');

		assert.notOk(statusPageObject.postUpdateBtnExists, 'Post update btn does not exist');

		await statusPageObject.clickSMName();

		assert.ok(statusPageModalObject.details.isOpen, 'Status Maintenance Details Modal is open');

		assert.notOk(statusPageModalObject.details.isMoreOptionsVisible, 'More options button does not exist');
	});

	test('should hide publish button when the status page limit is reached', async function(assert) {
		// Limit is reached when statusMaintenances.length >= statusPages.length (all pages have a maintenance)
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		await renderComponent({
			model: changeModel,
		});

		// One SM and one statusPage → isLimitReached = true → publish btn is disabled
		assert.ok(statusPageObject.publishMWBtnExists, 'Publish mw btn exists');
		assert.ok(statusPageObject.disabledPublishMWBtnExists, 'Publish mw btn is disabled when limit is reached');
	});

	test('should not show action buttons when user has no upsert permissions', async function(assert) {
		stubCurrentUser({
			scoped_privileges: { 0: [], 1: [], 2: [], 3:[] },
			privileges: []
		});

		await renderComponent({
			permissions: { canView: true }
		});

		assert.ok(statusPageObject.associatedSMCardExists, 'Associated SM card exists');
		assert.notOk(statusPageObject.postUpdateBtnExists, 'Post update btn is not shown without permissions');
		assert.notOk(statusPageObject.publishMWBtnExists, 'Publish mw btn is not shown without permissions');
	});

	test('should show empty state message when user has no upsert permissions and no SM present', async function(assert) {
		const changeServerData = this.server.create('change', 'withRequester', 'withPlannedStartDate', 'withPlannedEndDate', 'withMaintenanceWindow');
		const changeModel = await this.store.findRecord('change', changeServerData.id, { include: 'requester' });

		stubCurrentUser({ privileges: [] });

		await renderComponent({
			model: changeModel,
			statusMaintenances: A([]),
			permissions: { canView: true }
		});

		assert.equal(
			statusPageObject.publishMsgText,
			t('fs.changes.maintenance_window.publish_message'),
			'Status page widget with empty state text is visible'
		);
	});

	test('should validate publish button visibility based on permissions and maintenance state', async function (assert) {
		stubCurrentUser(TEST_USER);

		// Capture before first renderComponent overrides it via setProperties
		const originalStatusMaintenances = A([...this.statusMaintenances]);

		let changeServerData = this.server.create(
			'change',
			'withRequester',
			'withPlannedStartDate',
			'withPlannedEndDate',
			'withMaintenanceWindow'
		);
		let changeModel = await this.store.findRecord(
			'change',
			changeServerData.id,
			{ include: 'requester' }
		);

		// Publish button enabled: has SM slot available (no existing SM)
		await renderComponent({
			model: changeModel,
			statusMaintenances: A([]),
		});
		assert.ok(statusPageObject.widgetExists, 'Status page widget exists');
		assert.ok(statusPageObject.publishMWBtnExists, 'Publish mw btn is visible with upsert permission');
		assert.notOk(
			statusPageObject.disabledPublishMWBtnExists,
			'Publish mw btn is enabled (limit not reached)'
		);

		// Publish button disabled: limit reached (1 SM, 1 status page)
		await renderComponent({
			model: changeModel,
			statusMaintenances: originalStatusMaintenances,
		});
		assert.ok(
			statusPageObject.disabledPublishMWBtnExists,
			'Publish mw btn is disabled when limit is reached'
		);
	});

	test('should show Delete when user has delete privilege', async function (assert) {
		stubCurrentUser({
			...TEST_USER,
			privileges: [
				'upsert_change_status_page_maintenances',
				'delete_change_status_page_maintenances',
			],
			scoped_privileges: {
				0: [
					'upsert_change_status_page_maintenances',
					'delete_change_status_page_maintenances',
				],
			},
		});

		await renderComponent();
		await statusPageObject.clickSMName();
		await statusPageModalObject.details.clickMore();

		assert.ok(
			statusPageModalObject.details.isDeleteVisible,
			'Delete is visible'
		);
	});

	test('should hide Delete when user has only upsert privilege', async function (assert) {
		stubCurrentUser({
			...TEST_USER,
			privileges: ['upsert_change_status_page_maintenances'],
			scoped_privileges: {
				0: ['upsert_change_status_page_maintenances'],
			},
		});

		await renderComponent();
		await statusPageObject.clickSMName();
		await statusPageModalObject.details.clickMore();

		assert.ok(statusPageModalObject.details.isEditVisible, 'Edit is visible');
		assert.notOk(
			statusPageModalObject.details.isDeleteVisible,
			'Delete is hidden'
		);
	});

	test('should show edit and Delete when user has both upsert and delete privileges', async function (assert) {
		stubCurrentAccount({
			temp_features: [],
		});

		stubCurrentUser({
			...TEST_USER,
			privileges: [
				'upsert_change_status_page_maintenances',
				'delete_change_status_page_maintenances',
			],
			scoped_privileges: {
				0: [
					'upsert_change_status_page_maintenances',
					'delete_change_status_page_maintenances',
				],
			},
		});

		await renderComponent();
		await statusPageObject.clickSMName();
		await statusPageModalObject.details.clickMore();

		assert.ok(statusPageModalObject.details.isEditVisible, 'Edit is visible');
		assert.ok(
			statusPageModalObject.details.isDeleteVisible,
			'Delete is visible'
		);
	});
});
