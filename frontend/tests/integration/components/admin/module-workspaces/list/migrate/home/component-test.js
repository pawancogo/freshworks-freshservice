import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";

const ESM_TEST_USER = {
	privileges: ['admin_tasks'],
	userData: {
		privileged_workspaces: { manage_tickets: [8, 11, 9, 12, 23] }
	}
};
const ESM_TEST_ACCOUNT = {
	features: ['ws_configs_migration'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

const WS_TEST_USER = {
	isPlayGod: true,
	privileges: ['manage_workspace']
};

const WS_TEST_ACCOUNT = {
	temp_features: ['ws_configs_migration'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

module('Integration | Component | module-workspaces/list/migrate/home', function(hooks) {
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
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`<Admin::ModuleWorkspaces::Migrate::Home />`);
	}

	test('Should render migrate home page with loader',  async function(assert) {
		this.server.get('/api/_/workspaces/organize-workspace', () => {
			return { 'organize_workspace_status': 'in_progress' }
		});
		await renderComponent();
		assert.dom('.migrate-wrapper .shimmer-loader').exists('Loader is present when data is not populated');

		this.server.get('/api/_/workspaces/organize-workspace', () => {
			return { 'organize_workspace_status': 'completed' }
		});
		await renderComponent();
		assert.dom('.migrate-wrapper .shimmer-loader').doesNotExist('Loader is not present when data is not populated');
		assert.dom('.migrate-wrapper .migrate-card').exists('Migrate buttons are present when data is populated');

		const errorFlash = spyFlashMessage('danger');
		this.server.get('/api/_/workspaces/organize-workspace', {}, 500);
		await renderComponent();
		assert.ok(errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')));
	});

	test('it clone configuration disabled', async function(assert) {
		stubCurrentUser({...WS_TEST_USER, isPlayGod: false, privileges: ['invalid_privilege']});
		stubCurrentAccount(WS_TEST_ACCOUNT);

		await render(hbs`<Admin::ModuleWorkspaces::Migrate::Home />`);
		assert.dom('.migrate-card a[href*="config-sets"]').hasClass('disabled', 'Config sets link is disabled');
	});

	test('it clone configuration enabled', async function(assert) {
		stubCurrentUser(WS_TEST_USER);
		stubCurrentAccount(WS_TEST_ACCOUNT);

		await render(hbs`<Admin::ModuleWorkspaces::Migrate::Home />`);
		assert.dom('.migrate-card a[href*="config-sets"]').doesNotHaveClass('disabled', 'Config sets link is not disabled');
	});
});
