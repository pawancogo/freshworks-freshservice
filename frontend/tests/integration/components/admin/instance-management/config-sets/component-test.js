import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { htmlSafe } from '@ember/template';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import ELEMENTS from 'freshservice/tests/pages/components/admin/instance-management';
import formFields from 'freshservice/tests/pages/components/utils/form-fields';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

const ESM_TEST_USER = {
	privileges: ['admin_tasks'],
	isAdmin: true,
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	features: ['instance_management_enable'],
	isMultiWorkspaceMode: true,
	instanceId: 1,
	currentWorkspaceId: 8
};
const SELECTORS = {
	emptyState: '.empty-state',
	createBtn: '#create-config-btn',
	table: '#config-sets-table',
	tableSortDropdown: '[data-test-id="table-sort-default-dropdown"]',
	actionsBtn: '.cell_default_action_item .more-btn',
	form: '.config-set-form',
	submitBtn: '#config-set-footer button[type="submit"]',
	confirmModal: '.ember-modal-confirm',
	targetInstanceField: '[data-test-field-name="targetInstanceId"]',
	targetWorkspaceField: '[data-test-field-name="targetWorkspaceId"]'
}

let INSTANCES;

module('Integration | Component | admin/instance-management/config-sets', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload(workspaceListData);
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		this.router = this.owner.lookup('service:router');

		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
		this.server.loadFixtures('users');
		this.server.createList('config-set', 10);
		INSTANCES = this.server.createList('cloned-instance', 1);
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`<Admin::InstanceManagement::ConfigSets::List
							@disableConfigBtn	= {{this.disabled}}
							@clonedInstances	= {{this.instances}}
							@isMigratePage		= {{this.isMigratePage}}
						/>`);
	}

	test('Should render workspace migrate config sets',  async function(assert) {
		this.server.get('/api/_/ws/8/instance-management/config-sets', () => {
			return {
				config_sets: []
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::Migrate::Configs />`);
		assert.dom(SELECTORS.emptyState).exists({count: 1});
		assert.dom(SELECTORS.createBtn).exists({count: 1}, 'Config set button is present');
	});

	test('Should show config sets empty state',  async function(assert) {
		this.server.get('/api/_/ws/8/instance-management/config-sets', () => {
			return {
				config_sets: []
			}
		});
		this.disabled = true;
		this.instances = [];
		await renderComponent();
		
		assert.dom(SELECTORS.emptyState).exists({count: 1});
		assert.dom(SELECTORS.createBtn).exists({count: 1}, 'Config set button is present');
		assert.dom(SELECTORS.createBtn).hasClass('disabled', 'Create button is disabled when instances are not created');

		this.disabled = false;
		this.instances = INSTANCES;
		await renderComponent();

		assert.dom(SELECTORS.createBtn).doesNotHaveClass('disabled', 'Create button is enabled when instances are present');
	});

	test('Should show config sets table',  async function(assert) {
		await renderComponent();
		assert.dom(SELECTORS.table).exists({count: 1}, 'Table is present');
		assert.dom(SELECTORS.tableSortDropdown).exists({count: 1}, 'Table has sort dropdown');
		await formFields.selectBasicDropdown('table-sort-default-dropdown', 'fs.instance_management.config_set.name');
		assert.dom(SELECTORS.table).exists({count: 1}, 'Table is refreshed after sorting');
	});

	test('Should open create config sets form',  async function(assert) {
		this.server.get('/api/_/ws/8/instance-management/config-sets', () => {
			return {
				config_sets: []
			}
		});
		this.disabled = false;
		this.isMigratePage = false;
		this.instances = INSTANCES;
		const successFlash = spyFlashMessage('success');

		await renderComponent();

		await ELEMENTS.CONFIG_SETS.createBtn();
		assert.dom(SELECTORS.form).exists({count: 1}, 'Create config set form is opened');
		assert.dom(SELECTORS.targetInstanceField).exists({count: 1}, 'Create config set form has target instance field');
		await ELEMENTS.CONFIG_SETS.FORM.closeBtn();
		assert.dom(SELECTORS.form).doesNotExist('Create config set form is closed');

		// created config with target instance field
		await ELEMENTS.CONFIG_SETS.createBtn();
		assert.dom(SELECTORS.submitBtn).hasAttribute('disabled');
		await ELEMENTS.CONFIG_SETS.FORM.nameField('new config set 1');
		assert.dom(SELECTORS.submitBtn).doesNotHaveAttribute('disabled');

		await formFields.selectSingle('targetInstanceId', this.instances[0]);
		await ELEMENTS.CONFIG_SETS.FORM.submitBtn();
		assert.ok(successFlash.calledWith(htmlSafe(this.intl.t('fs.instance_management.config_set.create_success_msg', {name: 'new config set 1'}))), 'Create success msg shown');

		// with migrate page
		this.isMigratePage = true;
		await renderComponent();

		// created config with target workspace field
		await ELEMENTS.CONFIG_SETS.createBtn();
		assert.dom(SELECTORS.targetWorkspaceField).exists({count: 1}, 'Create config set form has target workspace field');
		await ELEMENTS.CONFIG_SETS.FORM.nameField('new config set 2');
		await formFields.selectSingle('targetWorkspaceId', workspaceListData[1]);
		await ELEMENTS.CONFIG_SETS.FORM.submitBtn();
		assert.ok(successFlash.calledWith(htmlSafe(this.intl.t('fs.instance_management.config_set.create_success_msg', {name: 'new config set 2'}))), 'Create success msg shown');
	});

	test('Check for action menu ',  async function(assert) {
		this.disabled = false;
		this.instances = INSTANCES;

		const successFlash = spyFlashMessage('success');
		await renderComponent();

		// edit
		await formFields.selectBasicDropdown('config-set-action-menu', 'fs.common.edit');
		assert.dom(SELECTORS.targetInstanceField).exists({count: 1}, 'Create config set edit form has target instance field');		
		assert.equal(find('input[name="config-set[name]"]').value, this.server.db.configSets[0].name, 'Edit config set form name is populated');
		await ELEMENTS.CONFIG_SETS.FORM.closeBtn();
		assert.dom(SELECTORS.form).doesNotExist('Create config set edit form is closed');
		
		// delete
		await formFields.selectBasicDropdown('config-set-action-menu', 'fs.common.delete');
		assert.dom(SELECTORS.confirmModal).exists({count: 1}, 'Create config set delete warning is shown');

		await ELEMENTS.CONFIG_SETS.deleteConfirmBtn();
		assert.dom(SELECTORS.confirmModal).doesNotExist('Delete config set confirm modal is closed');
		assert.ok(successFlash.calledWith(this.intl.t('fs.instance_management.config_set.delete.success_msg')), 'Delete success msg shown');

		this.server.db.configSets.remove();
		this.server.createList('config-set', 1, 'withCompletedState');
		await renderComponent();
		assert.dom(SELECTORS.actionsBtn).doesNotExist('Completed config set does not have actions button');

		// with migrate page
		this.server.db.configSets.remove();
		this.server.createList('config-set', 1, 'withWorkspace');
		this.isMigratePage = true;
		await renderComponent();

		await formFields.selectBasicDropdown('config-set-action-menu', 'fs.common.edit');
		assert.dom(SELECTORS.targetWorkspaceField).exists({count: 1}, 'Edit config set form has target workspace field');
	});

	test('Should update config set edit form',  async function(assert) {
		this.disabled = false;
		this.instances = INSTANCES;
		this.isMigratePage = false;

		const successFlash = spyFlashMessage('success');
		await renderComponent();

		await formFields.selectBasicDropdown('config-set-action-menu', 'fs.common.edit');
		assert.equal(find('input[name="config-set[name]"]').value, this.server.db.configSets[0].name, 'Edit config set form name is populated');
		await ELEMENTS.CONFIG_SETS.FORM.nameField('update config set');
		await ELEMENTS.CONFIG_SETS.FORM.submitBtn();
		assert.ok(successFlash.calledWithExactly(htmlSafe(this.intl.t('fs.instance_management.config_set.update_success_msg', {name: 'update config set'}))), 'Update success msg shown');

		// check for error cases
		const errorFlash = spyFlashMessage('danger');
		const errors = [{ detail: { field: 'name', message: 'Target account doesnot have workspace' } }];
		this.server.put('/api/_/ws/8/instance-management/config-sets/1', { errors }, 500);

		await renderComponent();
		await formFields.selectBasicDropdown('config-set-action-menu', 'fs.common.edit');
		await ELEMENTS.CONFIG_SETS.FORM.nameField('update config set 2');
		await ELEMENTS.CONFIG_SETS.FORM.submitBtn();
		assert.ok(errorFlash.calledWith('Target account doesnot have workspace'));
	});
});
