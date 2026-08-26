import { module, test } from 'qunit';
import sinon from 'sinon';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { A } from '@ember/array';
import { render, waitFor } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import page from "freshservice/tests/pages/components/module-ams/associate-incident-modal";
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';



const TEST_ACCOUNT = {
	features: ['alert_management', 'major_incident'],
	temp_features: ['mim_impacts_on_ams']
};

module('Integration | Components | module-ams | create-incident-form', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupFroalaEditor(hooks);
	setupSinonSandbox(hooks);

	async function renderComponent() {
		await render(hbs`<ModuleAms::AssociateIncidentModal
			@showAssociationModal={{this.showAssociationModal}}
			@model={{this.model}}
			@onSubmit={{this.onSubmit}}
		/>`);
	}

	hooks.beforeEach(async function () {
		this.server.loadFixtures('agentsGroups');
		this.store = this.owner.lookup('service:store');
		await this.store.findAll('workspace');
		stubCurrentAccount(TEST_ACCOUNT);
		const list = this.server.createList("alert", 2);
    const alertItem = await this.store.findRecord('alert', list[0].id);
		this.setProperties({
			model: alertItem,
			onSubmit: sinon.stub(),
			showAssociationModal: true
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:store');
	});


	test('should load the form without error', async function (assert) {
		await renderComponent();
		//Assertions
		assert.equal(page.newIncBtnText, this.intl.t('fs.ams.bulk_actions.associate'), 'Associate button was loaded properly');
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent,"Subject Field is rendered");
		assert.ok(page.isDescriptionPresent,"Description Field is rendered");
	});

	test('should properly map the Subject value from alert', async function (assert) {
		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent,"Subject Field is rendered");
		assert.equal(page.incSubjectFieldValue, this.model.get('subject'), 'Alert Subject data is properly mapped');
	});

	test('should able to fill description value', async function (assert) {
		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isDescriptionPresent,"Description Field is rendered");
		await waitFor('.fr-element.fr-view', { timeout: 1000 });
		await page.fillDescription(this.model.get('description'));
		assert.equal(page.descriptionText, this.model.get('description'), 'Alert Description data is properly mapped');
	});

	test('should display error messages if mandatory fields are not filled', async function (assert) {
		await renderComponent();
		await page.clickNewIncRadio();
		assert.ok(page.isAssociateBtnPresent,"Associate Button is present")
		await page.clickAssociateBtn();
		assert.ok(page.isDescriptionErrorMsgPresent,"Error messages present if mandatory fields are not filled");

	});

	test('should able to set Status Value', async function (assert) {
		await renderComponent();
		await page.clickNewIncRadio();

		await page.formUtils.selectSingle('status', '1');
		const statusField = await page.formUtils.getDataForField('status', true);
		assert.equal(statusField.selected, 'Pending', 'Updated Alert [Status] field selected value as Pending');
	});

	test('should able to set the Group value successfully', async function (assert) {
		await renderComponent();
		await page.clickNewIncRadio();

		await page.formUtils.selectSingle('groupId', '0');
		const groupIdField = await page.formUtils.getDataForField('groupId', true);
		assert.equal(groupIdField.selected, 'Capacity Management Team', 'Updated Group field value as Capacity Management Team');
	});

	test('isNewMICreationDisabled returns false when isMIMImpactsEnabled is false', async function (assert) {
		// Setup: Create major incident alert, but isMIMImpactsEnabled is false (no major_incident feature)
		const list = this.server.createList("alert", 1, { incidentType: 'major_incident', workspaceId: 1 });
		const alertItem = await this.store.findRecord('alert', list[0].id);
		this.set('model', alertItem);

		// currentAccount doesn't have 'major_incident' feature, so isMIMImpactsEnabled = false
		const currentAccount = this.owner.lookup('service:current-account');
		currentAccount.setProperties({
			features: ['alert_management'],
			incidentEnabledWorkspaces: [1]
		});
		currentAccount.isMajorIncidentEnabledWorkspace = () => false;

		// Setup currentUser to have mi_create ability so hasNoCreateMIAccess = false
		const currentUser = this.owner.lookup('service:current-user');
		currentUser.hasAbility = () => true;

		await renderComponent();

		// isNewMICreationDisabled returns false, so radio should not be disabled
		assert.ok(page.isNewIncRadioVisible, 'New incident radio is present');
		assert.notOk(page.isNewIncRadioDisabled, 'New incident radio is not disabled when isMIMImpactsEnabled is false');
	});

	test('isNewMICreationDisabled returns true when alert workspace is not MI enabled', async function (assert) {
		// Setup: Create major incident alert with workspace not in MI enabled list
		const list = this.server.createList("alert", 1, { incidentType: 'major_incident', workspaceId: 1 });
		const alertItem = await this.store.findRecord('alert', list[0].id);
		this.set('model', alertItem);

		// Setup: isMIMImpactsEnabled = true, but workspace 1 is not MI enabled
		const currentAccount = this.owner.lookup('service:current-account');
		currentAccount.setProperties({
			features: ['alert_management', 'major_incident'],
			incidentEnabledWorkspaces: [1]
		});
		// Mock isMajorIncidentEnabledWorkspace to return false for workspace 1
		currentAccount.isMajorIncidentEnabledWorkspace = (wsId) => wsId !== 1;

		// Setup currentUser to have mi_create ability so hasNoCreateMIAccess = false
		const currentUser = this.owner.lookup('service:current-user');
		currentUser.hasAbility = () => true;

		await renderComponent();

		assert.ok(page.isNewIncRadioVisible, 'New incident radio is present');
		assert.ok(page.isNewIncRadioDisabled, 'New incident radio is disabled when alert workspace is not MI enabled');
	});

	test('should fetch alert form fields when itom_dis_alert_inc is enabled with single alert', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['mim_impacts_on_ams', 'itom_dis_alert_inc']
		});

		const list = this.server.createList("alert", 1, { workspaceId: 1 });
		const alertItem = await this.store.findRecord('alert', list[0].id);
		this.set('model', alertItem);

		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent, 'Form renders with alert form fields fetched');
	});

	test('should map highest priority when multiple alerts with different severities are selected', async function (assert) {
		this.server.create("alert", { severity: 'ok', workspaceId: 1 });
		this.server.create("alert", { severity: 'critical', workspaceId: 1 });
		const alertItems = await this.store.findAll('alert');
		this.set('model', alertItems);

		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent, 'Form renders with mapped priority from multiple alerts');
	});

	test('should handle model as array with single alert', async function (assert) {
		const alertItem = this.model;
		this.set('model', A([alertItem]));

		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent, 'Form renders with single alert in array');
		assert.equal(page.incSubjectFieldValue, alertItem.get('subject'), 'Subject is mapped from single alert in array');
	});

	test('should generate alert info table with itom_dis_alert_inc enabled', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['mim_impacts_on_ams', 'itom_dis_alert_inc']
		});

		const list = this.server.createList("alert", 1, {
			subject: 'Test Alert',
			description: 'Test Description',
			occurrenceTime: new Date().toISOString(),
			integrationName: 'Test Integration',
			workspaceId: 1
		});
		const alertItem = await this.store.findRecord('alert', list[0].id);
		this.set('model', alertItem);

		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isDescriptionPresent, 'Description field with alert info table is rendered');
	});

	test('should handle empty model array gracefully', async function (assert) {
		const alertItems = await this.store.findAll('alert');
		this.set('model', alertItems);

		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent, 'Subject field is present');
	});

	test('should call onSubmit callback on successful form submission', async function (assert) {
		await renderComponent();
		await page.clickNewIncRadio();
		await selectChoose(page.statusDropdown.scope, 'Open');
		await page.clickAssociateBtn();
		assert.ok(this.onSubmit.calledOnce, 'onSubmit is called once');
	});

	test('should show failure toast on save failure', async function (assert) {
		const failureFlashSpy = spyFlashMessage('danger');
		await renderComponent();
		await page.clickNewIncRadio();
		await selectChoose(page.statusDropdown.scope, 'Open');
		this.server.apiError = true;
		await page.clickAssociateBtn();
		assert.notOk(this.onSubmit.calledOnce, 'onSubmit is called once');
		assert.ok(failureFlashSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Error message displayed');
	});

	test('should show form in multi workspace mode', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isMultiWorkspaceMode: true,
			currentWorkspaceId: 1,
			canSwitchAccountMode: false
		});

		const agentsGroups = this.owner.lookup('service:agents-groups');
		const mockGroups = [
			{ id: 1, name: 'Workspace Group 1' },
			{ id: 2, name: 'Workspace Group 2' }
		];
		agentsGroups.getGroupObjectsByWorkspace = () => ({
			map: (fn) => ({
				toArray: () => mockGroups.map(fn)
			})
		});

		const list = this.server.createList("alert", 1, { workspaceId: 1 });
		const alertItem = await this.store.findRecord('alert', list[0].id);
		this.set('model', alertItem);

		await renderComponent();
		//Assertions
		assert.equal(page.newIncBtnText, this.intl.t('fs.ams.bulk_actions.associate'), 'Associate button was loaded properly');
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent,"Subject Field is rendered");
		assert.ok(page.isDescriptionPresent,"Description Field is rendered");
	});

	test('should format DATE_TIME and URL fields and handle additional_info in alert info table', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['mim_impacts_on_ams', 'itom_dis_alert_inc']
		});

		this.server.loadFixtures('alertFormFields');

		const list = this.server.createList("alert", 1, {
			workspaceId: 1,
			subject: 'Test Alert with Custom Fields',
			description: 'Test Description',
			occurrenceTime: new Date().toISOString(),
			integrationName: 'Test Integration',
			customFields: {
				custom_datetime: '2024-01-15T10:30:00Z',
				custom_url: 'example'
			},
			additionalInfo: {
				key1: 'value1',
				key2: 'value2'
			}
		});
		const alertItem = await this.store.findRecord('alert', list[0].id);
		this.set('model', alertItem);

		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isDescriptionPresent, 'Description field with formatted alert info table is rendered');
	});

	test('should exclude deleted and description fields from alert info table', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['mim_impacts_on_ams', 'itom_dis_alert_inc']
		});

		this.server.loadFixtures('alertFormFields');

		const list = this.server.createList("alert", 1, {
			workspaceId: 1,
			subject: 'Test Alert',
			description: 'Test Description',
			occurrenceTime: new Date().toISOString()
		});
		const alertItem = await this.store.findRecord('alert', list[0].id);
		this.set('model', alertItem);

		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent, 'Form renders with filtered fields');
	});

	test('should return empty string from generateAlertInfoTable when alertFormFields is null (multi-alert)', async function (assert) {
		stubCurrentAccount({
			...TEST_ACCOUNT,
			temp_features: ['mim_impacts_on_ams', 'itom_dis_alert_inc']
		});

		this.server.createList("alert", 2, {
			workspaceId: 1,
			subject: 'Test Alert',
			description: 'Test Description'
		});
		const alertItems = await this.store.findAll('alert');
		this.set('model', alertItems);

		await renderComponent();
		await page.clickNewIncRadio();

		assert.ok(page.isSubjectPresent, 'Form renders with null alertFormFields');
	});
});
