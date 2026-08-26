import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { htmlSafe } from '@ember/template';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import ELEMENTS from 'freshservice/tests/pages/components/admin/instance-management';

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

module('Integration | Component | admin/instance-management/config-sets/summary', function(hooks) {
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
		this.route = this.owner.lookup('route:admin/instance-management/config-sets/review');
		this.router = this.owner.lookup('service:router');
		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8');
		this.server.createList('config-set', 1);
		this.server.createList('config-set', 1, 'withCompletedState');
		this.server.createList('config-set', 1, 'withWorkspace');
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`<Admin::InstanceManagement::ConfigSets::Summary @model={{this.model}} />`);
	}

	async function renderMigrateComponent() {
		await render(hbs`<Admin::InstanceManagement::ConfigSets::Summary @model={{this.model}} @isMigratePage={{true}} />`);
	}

	test('Should render sync summary page with computing actions',  async function(assert) {
		this.model = await this.route.model({ id: 2 }); // completed status
		await renderComponent();
		assert.dom('.config-review-page').exists({count: 1});
		assert.dom('#sync-configs').doesNotExist('Doesnot have Sync configs button');

		this.model = await this.route.model({ id: 1 }); // not initiated status
		// computing actions failed
		this.server.get('/api/_/ws/8/instance-management/config-sets/1/calculate-action-status-response', () => {
			return { 'status': 'ok', 'message': 'action_status_failed' }
		});
		const errorFlash = spyFlashMessage('danger');
		await renderComponent();
		assert.dom('.empty-state').exists({count: 1}, 'Reading configs state is shown');
		assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')));

		this.server.get('/api/_/ws/8/instance-management/config-sets/1/calculate-action-status-response', () => {}, 500);
		await renderComponent();
		assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')));
	});

	test('Should render sync summary page with selected configs',  async function(assert) {
		// computing actions - completed
		this.model = await this.route.model({ id: 1 }); // not initiated status
		this.server.get('/api/_/ws/8/instance-management/config-sets/1/calculate-action-status-response', () => {
			return { 'status': 'ok', 'message': 'action_status_completed' }
		});
		const successFlash = spyFlashMessage('success');
		await renderComponent();
		assert.dom('#sync-configs').exists({count: 1}, 'Has Sync configs button');
		assert.dom('.ui-components-side-nav-container').exists({count: 1}, 'Has configs side nav');
		assert.dom('.empty-state').doesNotExist('Doesnot have computing configs state');
		assert.dom('.sync-summary-table .ember-table-wrap').exists({count: 1}, 'Has selected configs table');
		
		await ELEMENTS.CONFIG_SETS.configTypesNavGroup();
		assert.dom('.ui-components-side-nav li.has-group').doesNotHaveClass('collapsed', 'Group is expanded');
		
		await ELEMENTS.CONFIG_SETS.configTypesNavGroupBtn();
		assert.dom('.ui-components-side-nav li.has-group ul ul .side-nav-item').hasClass('active', 'Active class changed for sublevel item');

		await ELEMENTS.CONFIG_SETS.syncConfigsBtn();
		assert.ok(successFlash.calledWithExactly(htmlSafe(this.intl.t('fs.instance_management.configurations.sync_started_msg', {name: this.model.name, target: this.model.targetAccountName}))), 'Sync started msg shown');

		// migrate workspaces review page
		this.route = this.owner.lookup('route:admin/workspaces/migrate/config-sets/review');
		this.model = await this.route.model({ id: 3 });
		await renderMigrateComponent();
		await ELEMENTS.CONFIG_SETS.syncConfigsBtn();
		assert.ok(successFlash.calledWithExactly(htmlSafe(this.intl.t('fs.workspaces.migrate.config_set.sync_started_msg', {name: this.model.name, target: this.model.targetWorkspace.name}))), 'Sync started msg shown for migrate page');

		const errorFlash = spyFlashMessage('danger');
		const errors = [{ message: 'Workspace not present in target account' }];
		this.server.post('/api/_/ws/8/instance-management/config-sets/3/selective-sync', { errors }, 500);
		await renderMigrateComponent();
		await ELEMENTS.CONFIG_SETS.syncConfigsBtn();
		assert.ok(errorFlash.calledWith('Workspace not present in target account'));

		this.server.get('/api/_/ws/8/instance-management/config-sets/3/config-set-items', {}, 500);
		await renderComponent();
		assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')));
	});

	test('should render breadcrumb properly for migrate page', async function(assert) {
		this.model = await this.route.model({ id: 2 });
		await renderMigrateComponent();

		assert.dom('.long-breadcrumbs').exists('Breadcrumb rendered properly');
		assert.dom('[data-test-id="go-to-workspaces"]').exists('First level rendered properly');
		assert.dom('[data-test-id="organize-workspaces"]').exists('Second level rendered properly');
		assert.dom('[data-test-id="clone-configs"]').exists('Third level rendered properly');
	});
});
