import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { selectChoose } from 'ember-power-select/test-support';
import { serviceCreateForm, serviceCreateAttachment, serviceCreateFooter } from 'freshservice/tests/pages/components/module-ams/services/create/form';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import TimeUtil from 'freshservice/utils/time-util';
import workspace from "freshservice/utils/workspace";
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import { setupDropbox } from 'freshservice/tests/lib/test-helpers/setup-dropbox';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { pad } from 'freshservice/utils/common';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const TEST_USER = {
	privileges: ['manage_ci', 'delete_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['delete_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management']
};

const clearStorages = () => {
	window.localStorage?.clear();
	window.sessionStorage?.clear();
	resetStorages();
};

const MULTI_WS_ACCOUNT = {
	...TEST_ACCOUNT,
	temp_features: [],
	hasWorkspaceFeature: () => false,
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

const setUpUsersForMultiWorkspace = (user = {}, account = {}) => {
	stubCurrentUser({
		...TEST_USER,
		userData: {
			privileged_workspaces: {
				manage_ci: [8, 11, 9, 12, 23]
			}
		},
		...user
	});
	stubCurrentAccount({
		...MULTI_WS_ACCOUNT,
		...account,
		temp_features: ['sf_user_search_enhancement'],
		installedApps: {
			dropbox: '12345'
		}
	});
};

async function setupModel(data = {}, traits = []) {
	// create a record
	const attributes = {
		id: 1,
		display_id: 1,
		workspace_id: 8,
		department_id: 9085,
		user_id: 1,
		department_name: 'Customer Support',
		...data
	};
	this.server.create('service', attributes, ...traits);

	const serviceDetails = await this.servicesService.getServiceDetails.perform(attributes.id);
	this.setProperties({
		serviceDetails: serviceDetails
	});
}

async function renderComponent() {
	await render(hbs`
		<ModuleAms::Services::Create::Form @model={{this.serviceDetails}} @isEditMode={{this.isEditMode}} @onSuccess={{this.onEditSuccess}}/>
		<div id="service-create-model-footer"></div>
	`);
}

function getFormattedDate() {
	this.moment = this.owner.lookup('service:moment');
	this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');
	const date = new Date(),
				time = '01:00 AM',
				formattedDate = TimeUtil.formatDate(date, 'YYYY-MM-DD', this.moment, this.dateTimeFormats),
				[year, month] = formattedDate.split('-'),
				combinedDate = `${formattedDate} ${time}`,
				finalDate = new Date(combinedDate);

	return {
		formattedDate,
		time,
		year,
		month,
		finalDate
	}
}

module('Integration | Component | module-ams/services/create/form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks,  {
		fs: {
			services: {
				status: {
					operational: 'Operational',
					needs_attention: 'Needs Attention'
				}
			}
		}
	});
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		setUpUsersForMultiWorkspace();
		this.server.loadFixtures('workspaces', 'asset-types', 'asset-type-fields', 'departments', 'locations');

		this.server.avoidUsingFixturesInAssetTypeFields = true;

		setupDropbox([{ name: 'Test.jpg', link: 'www.dropbox.com/test.jpg' }]);

		this.store = this.owner.lookup('service:store');
		this.servicesService = this.owner.lookup('service:services');
		this.isEditMode = true;

		this.sinon = getSinonContext();

		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
		this.store.pushPayload(workspaceListData);

		this.onEditSuccess = this.sinon.spy();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');

		clearStorages();
	});

	test('it should render form with existing data', async function (assert) {
		// ARRANGE
		await setupModel.call(this, {
			name: 'Service 1',
			type_fields: {
				health_11: 'Needs Attention'
			},
			workspace_id: 8
		}, ['withTypeFields']);

		// ACT
		await renderComponent();

		// ASSERT
		assert.equal(serviceCreateForm.health.text, 'Needs Attention', 'Service status is set to Needs Attention');
		assert.equal(serviceCreateForm.name.value, 'Service 1', 'Service name is set to Service 1');
		assert.equal(serviceCreateForm.workspace.name.text, 'HR Admin', 'Service workspace is set to HR Admin');
	});

	test('it should validate data', async function (assert) {
		// ARRANGE
		await setupModel.call(this, {
			name: '',
			type_fields: {
				health_11: null
			},
			workspace_id: null
		}, ['withTypeFields']);
		const validationMessage = this.intl.t('fs.services.create_form.mandatory_field');

		// ACT
		await renderComponent();
		await serviceCreateFooter.save.click();

		// ASSERT
		assert.equal(serviceCreateForm.validation.name.text, validationMessage, 'Name validation message is displayed');
		assert.equal(serviceCreateForm.validation.workspace.text, validationMessage, 'Workspace validation message is displayed');

		await serviceCreateForm.name.fillIn('Service 1');
		assert.equal(serviceCreateForm.validation.name.text, '', 'Error message for name is hidden');

		await selectChoose(serviceCreateForm.workspace.scope, 'HR Admin');
		assert.equal(serviceCreateForm.validation.workspace.text, '', 'Error message for workspace is hidden');

		await serviceCreateFooter.save.click();
		assert.ok(this.onEditSuccess.calledOnce, 'onEditSuccess is called');
	});

	test('it should attach a file', async function (assert) {
		// ARRANGE
		await setupModel.call(this);
		const fileName = 'test.txt';
		const attachment = [new File([fileName], fileName, { type: 'image/png' })];

		// ACT
		await renderComponent();
		await clickTrigger('.attach-files-btn');
		await triggerEvent(serviceCreateAttachment.selectList.file.scope, 'change', { files: attachment });
		// eslint-disable-next-line ember/no-settled-after-test-helper
		await settled();
		await serviceCreateFooter.save.click();
		await settled();
		const attachments = await this.serviceDetails.attachments;

		// ASSERT
		assert.equal(attachments.firstObject.contentFileName, fileName, 'File same as uploaded');
	});

	test('it should remove attached file', async function (assert) {
		// ARRANGE
		await setupModel.call(this);
		const fileName = 'test.txt';
		const attachment = [new File([fileName], fileName, { type: 'image/png' })];

		// ACT
		await renderComponent();

		await clickTrigger('.attach-files-btn');
		await triggerEvent(serviceCreateAttachment.selectList.file.scope, 'change', { files: attachment });
		await serviceCreateAttachment.remove.click();

		// ASSERT
		assert.equal(serviceCreateAttachment.fileList.length, 0, 'File is removed and hence not visible');
	});

	test('it should attach a cloud file', async function (assert) {
		// ARRANGE
		await setupModel.call(this);

		// ACT
		await renderComponent();
		await FormFields.addDropboxAttachment();
		await serviceCreateAttachment.remove.click();
		await FormFields.addDropboxAttachment();
		await serviceCreateFooter.save.click();
		await settled();
		const cloudFiles = await this.serviceDetails.cloudFiles;

		// ASSERT
		assert.equal(cloudFiles.firstObject.name, 'Test.jpg', 'File same as uploaded');
	});

	test('it should edit date time custom field', async function (assert) {
		// ARRANGE
		await setupModel.call(this, {}, ['withTypeFields']);
		this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');
		const date = getFormattedDate.call(this);

		// ACT
		await renderComponent();

		await FormFields.calendarSelectAnySingleDate('typeFields.untitled_11', pad(`${date.month - 1}`, 2), date.year, date.formattedDate);
		await selectChoose(serviceCreateForm.customDateTime.time.scope, date.time);
		await serviceCreateFooter.save.click();

		// ASSERT
		assert.equal(this.serviceDetails.typeFields.untitled_11, date.finalDate.toISOString(), 'Service status after save is equal');
	});

	test('it should edit custom fields and assignment fields', async function (assert) {
		// ARRANGE
		await setupModel.call(this, {}, ['withTypeFields']);

		this.server.avoidUsingFixturesInAssetTypeFields = true;
		this.server.assetTypeOptions = { additionalFields: true };

		const date = getFormattedDate.call(this);

		// ACT
		await renderComponent();

		await selectChoose(serviceCreateForm.health.scope, 'Needs Attention');
		await selectChoose(serviceCreateForm.workspace.scope, 'Legal Admin');
		await selectChoose(serviceCreateForm.type.scope, 'Business Service');
		await selectChoose('[data-test-field-name="locationId"] .ember-basic-dropdown', 'US');
		await FormFields.autocompleteSelectMultipleByText('departmentId', 'Support', 'Support Team', '');
		await FormFields.autocompleteSelectMultipleByText('userId', 'Support', 'Support Team', '');
		await selectChoose(serviceCreateForm.group.scope, 'Legal - Hardware Team')
		await FormFields.calendarSelectAnySingleDate('assignedOn', pad(`${date.month - 1}`, 2), date.year, date.formattedDate);
		await selectChoose('[data-test-field-name="assignedOn"] .time-picker-wrapper .ember-basic-dropdown', date.time);
		await selectChoose(serviceCreateForm.levels.first.scope, 'category 1');
		await selectChoose(serviceCreateForm.levels.second.scope, 'subcategory 1');
		await selectChoose(serviceCreateForm.levels.third.scope, 'item 1');
		await selectChoose(serviceCreateForm.customDropdown.scope, '<Hello&World>');
		await FormFields.autocompleteSelectMultipleByText('typeFields.lf_lookup_of_locations_for_service_1', 'ind', 'India');
		await serviceCreateFooter.save.click();

		// ASSERT
		assert.equal(this.serviceDetails.typeFields.lf_lookup_of_locations_for_service_1, 11, 'Lookup field is set to India');
		assert.equal(this.serviceDetails.typeFields.health_11, 'Needs Attention', 'Health is set to Needs Attention');
		assert.equal(this.serviceDetails.workspaceId, 12, 'Workspace Id is set to 12');
		assert.equal(this.serviceDetails.departmentName, 'Customer Support', 'Department name is Customer Support');
		assert.equal(this.serviceDetails.userId, '1', 'User Id is set');
		assert.equal(this.serviceDetails.assignedOn.toISOString(), date.finalDate.toISOString(), 'Assigned on is set to provided date');
	});

	test('it should show proper error message on save failure', async function (assert) {
		// ARRANGE
		await setupModel.call(this);
		const failureFlashSpy = spyFlashMessage('danger');
    const message = 'Something went wrong.';
		this.server.put('/api/_/services/:id', { errors: [{ message }] }, 400);

		// ACT
		await renderComponent();
		await selectChoose(serviceCreateForm.health.scope, 'Operational');
		await serviceCreateFooter.save.click();

		// ASSERT
		assert.ok(await failureFlashSpy.calledWith(message), 'Error messge displayed');
	});

	test('it should create a service', async function (assert) {
		// ARRANGE
		await setupModel.call(this, {}, ['withTypeFields']);
		this.isEditMode = false;
		this.router = this.owner.lookup('service:router');
		this.router.transitionTo = this.sinon.stub();

		// ACT
		await renderComponent();
		await serviceCreateForm.name.fillIn('Service New');
		await triggerEvent(serviceCreateForm.name.scope, 'mousedown');
		await selectChoose(serviceCreateForm.health.scope, 'Operational');
		await selectChoose(serviceCreateForm.workspace.scope, 'HR Admin');
		await serviceCreateFooter.save.click();

		// ASSERT
		assert.ok(this.router.transitionTo.calledWith('services.show'), 'Transition to called');
	});

});
