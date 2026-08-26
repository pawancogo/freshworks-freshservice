import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import formFields from 'freshservice/tests/pages/components/utils/form-fields';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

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

module('Integration | Component | admin/instance-management/sync-history', function(hooks) {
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
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`<Admin::InstanceManagement::SyncHistory::List/>`);
	}

	test('Should show sync history empty state',  async function(assert) {
		this.server.get('/api/_/ws/8/instance-management/config-sets/sync-history', () => {
			return {
				sync_history: [],
				meta: {}
			}
		});
		await renderComponent();
		assert.dom('.empty-state').exists({count: 1});
	});

	test('Should show sync history table',  async function(assert) {
		this.server.createList("sync-history", 5);
		await renderComponent();
		assert.dom('#sync-history-table').exists({count: 1}, 'Table is present');
		assert.dom('[data-test-id="table-sort-default-dropdown"]').exists({count: 1}, 'Table has sort dropdown');
		await formFields.selectBasicDropdown('table-sort-default-dropdown', 'fs.instance_management.config_set.name');
		assert.dom('#sync-history-table').exists({count: 1}, 'Table is refreshed after sorting');
	});
});
