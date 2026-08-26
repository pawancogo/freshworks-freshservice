import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import ELEMENTS from 'freshservice/tests/pages/components/admin/instance-management';
import formFields from 'freshservice/tests/pages/components/utils/form-fields';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';

const ESM_TEST_USER = {
	privileges: ['admin_tasks'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	features: ['instance_management_enable'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};
const SELECTORS = {
	configSetForm: '.config-set-form',
	confirmModal: '.ember-modal-confirm',
	customObjectsConfigSet: '.ui-components-side-nav [data-test-id="Custom Objects"]'
}

module('Integration | Component | admin/instance-management/config-sets/configurations', function(hooks) {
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
		this.route = this.owner.lookup('route:admin/instance-management/config-sets/show');
		this.router = this.owner.lookup('service:router');
		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
		this.server.loadFixtures('users');
		this.server.createList('config-set', 1);
		this.server.createList('config-set', 1, 'withCompletedState');
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`<Admin::InstanceManagement::ConfigSets::Configurations @model={{this.model}} />`);
	}

	test('Should render configs selection page',  async function(assert) {
		this.model = await this.route.model({ id: 2 }); // completed status
		await renderComponent();

		assert.dom('.config-selection-page').exists({count: 1});
		assert.dom('#save-configs').hasAttribute('disabled');

		this.model = await this.route.model({ id: 1 }); // not initiated status
		await renderComponent();
		assert.dom('#save-configs').doesNotHaveAttribute('disabled');

		// sort by name
		await formFields.selectBasicDropdown('table-sort-default-dropdown', 'fs.instance_management.configurations.config_name');
		assert.dom('.configurations-table .ember-table-wrap').exists({count: 1}, 'Table is refreshed after sorting');

		// configs sidenav cases
		assert.dom('.ui-components-side-nav-container').exists({count: 1}, 'Has configs side nav');
		assert.dom('.ui-components-side-nav-container li:first-child .side-nav-item').hasClass('active', 'First item is selected');

		await ELEMENTS.CONFIG_SETS.configTypesNavGroup();
		assert.dom('.ui-components-side-nav li.has-group').doesNotHaveClass('collapsed', 'Group is expanded');
		
		await ELEMENTS.CONFIG_SETS.configTypesNavGroupBtn();
		assert.dom('.ui-components-side-nav li.has-group ul ul .side-nav-item').hasClass('active', 'Active class changed for sublevel item');
		
		// Filter cases
		assert.dom('#view-query-form-trigger').doesNotHaveClass('enabled');

		await ELEMENTS.CONFIG_SETS.configsFilterBtn();
		assert.dom('.ember-modal-dialog.filter-modal').exists({count: 1}, 'Filter modal is opened');
		await ELEMENTS.CONFIG_SETS.configsFilterCancelBtn();
		assert.dom('.ember-modal-dialog.filter-modal').doesNotExist('Filter modal is Closed');

		await ELEMENTS.CONFIG_SETS.configsFilterBtn();
		await formFields.selectSingleByText('updatedAt', 'fs.common.any');
		await ELEMENTS.CONFIG_SETS.configsFilterApplyBtn();
		assert.dom('.ember-modal-dialog.filter-modal').doesNotExist('Filter modal is Closed');

		await ELEMENTS.CONFIG_SETS.configsFilterBtn();
		await formFields.selectSingleByText('updatedAt', 'fs.common.date.time_period');
		assert.dom('[data-test-field-name="createdAtDateRange"]').exists({count: 1}, 'Date range field is shown');
		await ELEMENTS.CONFIG_SETS.configsFilterApplyBtn();
		assert.dom('#view-query-form-trigger').hasClass('enabled', 'Filter is applied with enabled class');

		// config row selection
		await ELEMENTS.CONFIG_SETS.configsTableSelectFirstRecord(); // unselect saved item
		assert.equal(ELEMENTS.CONFIG_SETS.configsSelectedCount, '4', 'Total selected configs count updated for single record');
		await ELEMENTS.CONFIG_SETS.configsTableSelectFirstRecord(); // select saved item again
		assert.equal(ELEMENTS.CONFIG_SETS.configsSelectedCount, '5', 'Total selected configs count updated for single record');

		await ELEMENTS.CONFIG_SETS.configsTableSelectSecondRecord();
		assert.equal(ELEMENTS.CONFIG_SETS.configsSelectedCount, '6', 'Total selected configs count updated for single record');
		await ELEMENTS.CONFIG_SETS.configsTableSelectSecondRecord();
		assert.equal(ELEMENTS.CONFIG_SETS.configsSelectedCount, '5', 'Total selected configs count updated for single record');

		await ELEMENTS.CONFIG_SETS.configsTableSelectAll(); // one record is selected and select all will remove that row
		assert.equal(ELEMENTS.CONFIG_SETS.configsSelectedCount, '4', 'Total selected configs count updated for select all');
		await ELEMENTS.CONFIG_SETS.configsTableSelectAll(); // will select all records
		assert.equal(ELEMENTS.CONFIG_SETS.configsSelectedCount, '9', 'Total selected configs count updated for select all');
	});

	test('Should save configs and see dependencies',  async function(assert) {
		this.model = await this.route.model({ id: 1 }); // not initiated status
		const errorFlash = spyFlashMessage('danger');
		const successFlash = spyFlashMessage('success');
		await renderComponent();
		
		// Save and continue
		await ELEMENTS.CONFIG_SETS.configsSavebtn();
		assert.dom('.dependency-loader-modal').doesNotExist('Compute dependencies modal is not shown');
		assert.dom('.dependency-modal').exists({count: 1}, 'Dependencies modal is opened');
		assert.dom('#dependencies-table').exists({count: 1}, 'Dependencies table is rendered');
		await ELEMENTS.CONFIG_SETS.dependencyModalCloseBtn();
		assert.dom('.dependency-modal').doesNotExist('Dependencies modal is closed');

		// add dependencies
		await ELEMENTS.CONFIG_SETS.configsSavebtn();
		assert.dom('#dependencies-table').exists({count: 1}, 'Dependencies table is rendered');
		
		// sort dropdown
		await formFields.selectBasicDropdownByClassName('dependency-table-wrap .table-sort-default-dropdown', 'fs.instance_management.configurations.config_name');
		assert.dom('#dependencies-table').exists({count: 1}, 'Dependencies table is refreshed');

		// view references
		await clickTrigger('[data-test-id="view-references-menu"]');
		assert.dom('.config-reference-dropdown').exists({count: 1}, 'References dropdown is opened');
		assert.dom('.config-reference-dropdown ul li').exists({count: 1}, 'References dropdown has items listed');

		this.server.get('/api/_/ws/8/instance-management/config-sets/1234/view-references', {}, 500);
		await formFields.selectBasicDropdownByClassName('dependency-table-wrap .table-sort-default-dropdown', 'fs.instance_management.configurations.config_type');
		await clickTrigger('[data-test-id="view-references-menu"]');
		assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'References error msg shown');

		await ELEMENTS.CONFIG_SETS.addDependenciesBtn();
		assert.ok(successFlash.calledWith(this.intl.t('fs.instance_management.configurations.success_msg')), 'Configs added msg shown');

		// dependency is in progress
		this.server.put('/api/_/ws/8/instance-management/config-sets/1/calculate-dependencies', () => ({
			'status': 'ok', 'message': 'dependency_already_in_progress'
		}));
		await renderComponent();
		await ELEMENTS.CONFIG_SETS.configsSavebtn();
		assert.dom('.dependency-loader-modal').doesNotExist('Compute dependencies modal is not shown');
		assert.ok(errorFlash.calledWith(this.intl.t('fs.instance_management.dependencies.in_progress')), 'Dependency progress msg shown');
	});

	test('Should show dependencies error msgs',  async function(assert) {
		this.model = await this.route.model({ id: 1 }); // not initiated status
		const errorFlash = spyFlashMessage('danger');

		// missing depencies failed
		this.server.get('/api/_/ws/:id/instance-management/config-sets/:id/missing-dependency-response', () => ({
			'resp_code': 'failed'
		}));
		await renderComponent();
		await ELEMENTS.CONFIG_SETS.configsSavebtn();
		assert.dom('.dependency-loader-modal').doesNotExist('Compute dependencies modal is not shown');
		assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Dependency error msg shown');

		// single ws mode
		this.currentAccount.isSingleWsMode = true;
		await renderComponent();
		assert.notEqual(ELEMENTS.CONFIG_SETS.cofigTypessNavFirstItemText, 'Agent Groups', 'Global module is not shown');

		// global ws case
		this.currentAccount.isSingleWsMode = false;
		this.currentAccount.currentWorkspaceId = 1;
		await renderComponent();
		assert.equal(ELEMENTS.CONFIG_SETS.cofigTypessNavFirstItemText, 'Agents', 'Global module is shown');

		// error adding configs case
		const errors = [{ message: 'Target account doesnot have workspace' }];
		this.server.put('/api/_/ws/8/instance-management/config-sets/1', { errors }, 500);
		await ELEMENTS.CONFIG_SETS.configsSavebtn();
		assert.ok(errorFlash.calledWith('Target account doesnot have workspace'));
	});

	test('Should check for actions menu in configurations header',  async function(assert) {
		this.model = await this.route.model({ id: 1 }); // not initiated status
		const successFlash = spyFlashMessage('success');

		await renderComponent();
		await formFields.selectBasicDropdown('more-configs-menu', 'fs.common.edit');
		assert.equal(find('input[name="config-set[name]"]').value, this.model.name, 'Edit config set form name is populated');
		await ELEMENTS.CONFIG_SETS.FORM.closeBtn();
		assert.dom(SELECTORS.configSetForm).doesNotExist('Create config set edit form is closed');
		
		// delete
		await formFields.selectBasicDropdown('more-configs-menu', 'fs.common.delete');
		assert.dom(SELECTORS.confirmModal).exists({count: 1}, 'Create config set delete warning is shown');

		await ELEMENTS.CONFIG_SETS.deleteConfirmBtn();
		assert.dom(SELECTORS.confirmModal).doesNotExist('Delete config set confirm modal is closed');
		assert.ok(successFlash.calledWith(this.intl.t('fs.instance_management.config_set.delete.success_msg')), 'Delete success msg shown');
	});

	test('Should hide Custom objects in Global workspace if the account is or has old sandbox present',  async function(assert) {
		this.model = await this.route.model({ id: 2 });
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			currentWorkspaceId: 1,
			hasOrIsOldSandboxAccount: true,
		});
		
		await renderComponent();
		assert.dom(SELECTORS.customObjectsConfigSet).doesNotExist('Custom Objects is not shown in Global workspace config sets if the account is or has old sandbox present');
	});

	test('Should show Custom objects in Global workspace if the account is not or does not have old sandbox present',  async function(assert) {
		this.model = await this.route.model({ id: 2 });
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			currentWorkspaceId: 1,
			hasOrIsOldSandboxAccount: false,
		});
		
		await renderComponent();
		assert.dom(SELECTORS.customObjectsConfigSet).exists('Custom Objects is shown in Global workspace config sets if the account is not or does not have old sandbox present');
	});

	test('should render breadcrumb properly for migrate page', async function(assert) {
		this.model = await this.route.model({ id: 2 });
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			currentWorkspaceId: 1,
			hasOrIsOldSandboxAccount: false,
		});

		await render(hbs`<Admin::InstanceManagement::ConfigSets::Configurations @model={{this.model}} @isMigratePage={{true}}/>`);

		assert.dom('.long-breadcrumbs').exists('Breadcrumb rendered properly');
		assert.dom('[data-test-id="go-to-workspaces"]').exists('First level rendered properly');
		assert.dom('[data-test-id="organize-workspace"]').exists('Second level rendered properly');
		assert.dom('[data-test-id="clone-configs"]').exists('Third level rendered properly');
	});

	test('Should render Journey configurations with max selection limit ability', async function(assert) {
		assert.expect(6);
		this.model = await this.route.model({ id: 1 });
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			isMultiWorkspaceMode: false,
			currentWorkspaceId: 1,
			hasOrIsOldSandboxAccount: false
		});

		await render(hbs`<Admin::InstanceManagement::ConfigSets::Configurations @model={{this.model}} />`);
		await ELEMENTS.CONFIG_SETS.configTypesNavGroup();
		
		const journeysIndex = ELEMENTS.CONFIG_SETS.configTypesNavItems.toArray().findIndex(item => item.dataTestId === 'Journeys');
		await ELEMENTS.CONFIG_SETS.configTypesNavItems.objectAt(journeysIndex).navItemBtn.click();

		assert.true(ELEMENTS.CONFIG_SETS.isJourneysInfoMessageVisible, 'Journeys info message is shown');
		assert.false(ELEMENTS.CONFIG_SETS.isJourneysMaxLimitWarningMessageVisible, 'Journeys max limit warning message is not shown');

		await ELEMENTS.CONFIG_SETS.configsTableRows.objectAt(0).configRowCheckbox.click();
		await ELEMENTS.CONFIG_SETS.configsTableRows.objectAt(1).configRowCheckbox.click();
		await ELEMENTS.CONFIG_SETS.configsTableRows.objectAt(2).configRowCheckbox.click();
		await ELEMENTS.CONFIG_SETS.configsTableRows.objectAt(3).configRowCheckbox.click();
		await ELEMENTS.CONFIG_SETS.configsTableRows.objectAt(4).configRowCheckbox.click();

		assert.true(ELEMENTS.CONFIG_SETS.isJourneysMaxLimitWarningMessageVisible, 'Journeys max limit warning message is shown');

		assert.equal(ELEMENTS.CONFIG_SETS.configsTableRows.objectAt(5).configRowCheckbox.isDisabled, 'disabled', 'Journey config row checkbox is disabled if 5 configs are already selected');

		await ELEMENTS.CONFIG_SETS.configsTableRows.objectAt(4).configRowCheckbox.click();
		assert.false(ELEMENTS.CONFIG_SETS.isJourneysMaxLimitWarningMessageVisible, 'Journeys max limit warning message is not shown');
		assert.notEqual(ELEMENTS.CONFIG_SETS.configsTableRows.objectAt(5).configRowCheckbox.isDisabled, 'disabled', 'Journey config row checkbox is enabled back again if less than 5 configs are selected');
	});
});
