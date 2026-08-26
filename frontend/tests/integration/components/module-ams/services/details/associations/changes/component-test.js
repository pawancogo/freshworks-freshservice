import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import changeAssociations from 'freshservice/tests/pages/components/module-ams/services/details/associations/changes';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';


const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management']
};

const MULTI_WS_ACCOUNT = {
	...TEST_ACCOUNT,
	temp_features: ['sf_user_search_enhancement'],
	hasWorkspaceFeature: () => true,
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 11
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
		...account
	});
};

async function setupModel(data = {}, traits = []) {
	// create a record
	const attributes = {
		id: 1,
		display_id: 1,
		workspace_id: 8,
		user_id: 1,
		asset_ref_id: 11,
		asset_type_id: 11,
		...data
	};
	this.server.create('service', attributes, 'withTypeFields', ...traits);

	const record = await this.store.findRecord('service', attributes.id);

	this.setProperties({ model: record });
}

async function renderComponent() {
	await render(hbs`<ModuleAms::Services::Details::Associations::Changes @model={{this.model}} />`);
}

/**
 * TODO: Change to directly call the changes component during ERM cleanup
 */

module('Integration | Component | module-ams/services/details/associations/changes', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.server.loadFixtures('workspaces', 'asset-types', 'asset-type-fields', 'integrations');
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		this.store = this.owner.lookup('service:store');
		await setupModel.call(this);

		this.server.createList('change', 40, {
			assoc_assets: [this.model.id],
			workspace_id: 11,
			status: '1',
			priority: '1'
		});

		this.sinon = getSinonContext();
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');
	});

	test('it should render the Service Detail Associations - Changes tab', async function (assert) {
		setUpUsersForMultiWorkspace();
		await renderComponent();
		const change = this.server.schema.changes.all().filter((change) => change.assoc_assets.includes(this.model.id)).models[0];

		assert.equal(changeAssociations.items.objectAt(0).details.objectAt(0).name.text, change.subject, 'Should render name');
		assert.equal(changeAssociations.items.objectAt(0).properties.objectAt(0).priority.text, change.priority, 'Should render priority');
		assert.equal(changeAssociations.items.objectAt(0).properties.objectAt(0).status.text, change.status, 'Should render status');

		assert.equal(changeAssociations.items.length, 30, 'Should render 30 changes in a page');
		await changeAssociations.pagination.page.objectAt(1).click();
		assert.equal(changeAssociations.items.length, 10, 'Should render 10 changes in a page');
	});

	test('it should fail retrieving changes', async function (assert) {
		this.server.get('/api/_/services/:id/changes', () => new Response(400, {}, { errors:[] }));
		const failureFlashSpy = spyFlashMessage('danger');
    const expectedMsg = this.intl.t('fs.errors.something_went_wrong');

		await renderComponent();

		assert.ok(await failureFlashSpy.calledWith(expectedMsg), 'Error message displayed');
	});

});
