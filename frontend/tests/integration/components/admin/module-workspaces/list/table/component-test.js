import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, triggerEvent, find, waitUntil } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { set } from '@ember/object';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import workspaceList from 'freshservice/tests/pages/components/admin/module-workspaces/list';
import workspaceEdit from 'freshservice/tests/pages/components/admin/module-workspaces/edit';

module('Integration | Component | module-workspaces/list/table', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		await this.store.pushPayload({ 'workspaces': [...workspaceListData.workspaces] });
		stubCurrentUser({
			isWSPlayGod: true,
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: {
					view_admin: [8, 11, 9, 12, 23]
				},
				unaccessible_workspace_ids: []
			}
		});
		stubCurrentAccount({
			currentWorkspaceId: 1,
			isMultiWorkspaceMode: true,
			subscription: {subscription_plan: 'Enterprise'}
		});
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
	});

	test('should render workspace table', async function (assert) {
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		assert.dom('table').exists('worspace table exists');
	});

	test('Check all workspaces listed', async function (assert) {
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		assert.dom('tbody > tr').exists({ count: workspaceListData.workspaces.length }, 'All workspaces are listed');
	});

	test('Check all column rendered properly', async function (assert) {
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		assert.dom('[data-name="name"]').exists('worspace name column exists');
		assert.dom('[data-name="description"]').exists('worspace description column exists');
		assert.dom('[data-name="agentIds"]').exists('worspace agent count column exists');
		assert.dom('[data-name="state"]').exists('worspace state column exists');
		assert.dom('[data-name="name"]').exists('worspace name exists');
	});


	test('Should render searched workspace', async function (assert) {
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		await workspaceList.searchBox('Legal Admin');
		assert.dom('tr').exists({ count: 2 }, 'Only one workspace is listed');
		await workspaceList.searchBox('Admin');
		assert.dom('tr').exists({ count: 5 }, 'workspace which as admin in title are listed');
	});

	test('should render Primary tag content on hover', async function (assert) {
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		await triggerEvent(find('#ws-primary-tag .selector-name'), 'mouseover');
		assert.ok(workspaceEdit.primaryWSPopup);
	});

	test('it should show managers name and count', async function (assert) {
		assert.expect(3);
		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			subscription: { subscription_plan: 'Enterprise' },
			currentWorkspaceId: 1
		});
		stubCurrentUser({
			isMultiWorkspaceMode: true,
			privileges: ['view_agents']
		});
		this.server.get('/api/_/workspaces?include_managers=true', () => {
			return { 'workspaces': [...workspaceListData.workspaces] };
		});
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		assert.ok(workspaceEdit.workspaceManagerCell[0].isVisible, 'Workspace manager cell present');
		await triggerEvent(find('#more-manager-info'), 'mouseover');
		assert.ok(workspaceEdit.wsManagerPopup, 'Workspace manager popup visible on hover more managers');
		await triggerEvent(find('#more-manager-info'), 'mouseleave');
		await waitUntil(() => !workspaceEdit.wsManagerPopup, { timeout: 5000 });
		assert.notOk(workspaceEdit.wsManagerPopup, 'Workspace manager popup not visible on focus out');
	});

	test('it should show agent count', async function (assert) {
		assert.expect(1);
		stubCurrentAccount({
			currentWorkspaceId: 1,
			isMultiWorkspaceMode: true,
			subscription: { subscription_plan: 'Enterprise' },
			temp_features: ['esm_workspace_revamp']
		});
		stubCurrentUser({
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: {
					view_admin: [8, 11, 9, 12, 23]
				}
			},
			privileges: ['view_agents']
		});
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		assert.ok(find('[data-test-id="agent-count"]'), 'Agent count shown');
	});

	test('it should render state cell', async function (assert) {
		assert.expect(1);
		stubCurrentAccount({
			currentWorkspaceId: 1,
			isMultiWorkspaceMode: true,
			subscription: { subscription_plan: 'Enterprise' },
			temp_features: ['esm_workspace_revamp']
		});
		stubCurrentUser({
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: {
					view_admin: [8, 11, 9, 12, 23]
				}
			},
			privileges: ['view_agents']
		});
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		assert.ok(workspaceEdit.workspaceStateCell[0].isVisible, 'Workspace state cell present');
	});

	test('it should not show agent count if the user doesnt have view_agent privilege', async function (assert) {
		assert.expect(1);
		stubCurrentAccount({
			currentWorkspaceId: 1,
			isMultiWorkspaceMode: true,
			subscription: { subscription_plan: 'Enterprise' },
			temp_features: ['esm_workspace_revamp']
		});
		stubCurrentUser({
			isMultiWorkspaceMode: true,
			userData: {
				privileged_workspaces: {
					view_admin: [8, 11, 9, 12, 23]
				}
			}
		});
		await render(hbs`<Admin::ModuleWorkspaces::List />`);
		assert.notOk(find('[data-test-id="agent-count"]'), 'Agent count not shown');
	});
});
