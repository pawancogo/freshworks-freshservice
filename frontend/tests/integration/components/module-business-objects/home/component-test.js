import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";

const TEST_ACCOUNT = {
	features: ['business_object'],
	currentWorkspaceId: 8,
	hasOrIsOldSandboxAccount: true,
}

const TEST_ACCOUNT_WITH_FEATURE = {
	temp_features: ['personalized_onboarding'],
	features: ['business_object'],
	hasOrIsOldSandboxAccount: false,
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8,
}

const TEST_USER = {
	isPlayGod: true,
	userData: {
		privileged_workspaces: { edit_service_catalog: [8, 11, 9, 12, 23] }
	}
}

module('Integration | Component | module-business-objects | home', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			router: this.owner.lookup('service:router'),
			sinon: getSinonContext(),
		});

		//EmberWormhole expects provided id to exist within UI else error will be thrown.
		const createButtonGroupElement = document.createElement("div");
		createButtonGroupElement.setAttribute("id", "create-bo-grp");
		document.querySelector('#ember-testing').prepend(createButtonGroupElement);

		this.store.pushPayload(workspaceListData);

	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:current-user');
	})

	async function setupComponent(withFeature = true) {
		if (withFeature) {
			stubCurrentAccount(TEST_ACCOUNT_WITH_FEATURE);
			stubCurrentUser(TEST_USER);
		} else {
			stubCurrentAccount(TEST_ACCOUNT);
		}
		this.model = { local_bo_count: 2, global_bo_count: 2 };
		await render(hbs`<ModuleBusinessObjects::Home @meta={{this.model}} />`);
	}

	test('global_bo flag enabled: Should render the tab layout with both Global and local WS custom object', async function (assert) {
		await setupComponent.call(this);

		assert.dom('.bo-home-tabs').exists('Tabs layout should be rendered');
		// first child is global tab
		assert.dom('.bo-home-tabs .tabs__item:first-child [data-test-id="tab-title"]').containsText(`${this.intl.t('fs.common.global')} ${this.intl.t('fs.business_objects.alias_name')} 2`, 'Global tab should be rendered');
		assert.dom('.bo-home-tabs .tabs__item:last-child [data-test-id="tab-title"]').containsText(`HR Admin ${this.intl.t('fs.business_objects.alias_name')} 2`, 'Local WS tab should be rendered');
		assert.dom('.bo-home-tabs .tabs__item:last-child').hasClass('active', 'Local WS tab should be active by default');
		await click('.bo-home-tabs .tabs__item:first-child');
		assert.dom('.bo-home-tabs .tabs__item:first-child').hasClass('active', 'Global tab should be active after clicking');
		await click('.bo-home-tabs .tabs__item:last-child');
		assert.dom('.bo-home-tabs .tabs__item:last-child').hasClass('active', 'Local WS tab should be active after clicking');
	});

	// Global custom objects should not have the delete option

	test('global_bo flag enabled: Global custom object should not have delete option', async function (assert) {
		await setupComponent.call(this);
		await click('.bo-list-container .bo-list-item:first-child .ember-basic-dropdown-trigger button');
		assert.dom('.bo-list-container .bo-list-item:first-child [data-test-id="delete-bo"]').exists('Delete option should be available for Local custom object');
		// Switch to Global tab
		await click('.bo-home-tabs .tabs__item:first-child');
		await click('.bo-list-container .bo-list-item:first-child .ember-basic-dropdown-trigger button');
		assert.dom('.bo-list-container .bo-list-item:first-child [data-test-id="delete-bo"]').doesNotExist('Delete option should not be available for Global custom object');
	});

	test('global_bo flag enabled: Deleting local workspace custom object should update tab count', async function (assert) {
		await setupComponent.call(this);
		await click('.bo-list-container .bo-list-item:first-child .ember-basic-dropdown-trigger button');
		await click('.bo-list-container .bo-list-item:first-child [data-test-id="delete-bo"]');

		assert.dom('.delete-bo-modal').exists('Delete confirmation modal should be rendered');
		await click('.delete-bo-modal .ember-modal-footer [data-test-id="modal-submit"]');
		assert.dom('.bo-home-tabs .tabs__item:last-child [data-test-id="tab-title"]').containsText(`HR Admin ${this.intl.t('fs.business_objects.alias_name')} 1`, 'Count is updated in tab title');
	});

	test('global_bo flag enabled: Normal layout without tabs is rendered when the workspace is global', async function (assert) {
		let accountData = { ...TEST_ACCOUNT_WITH_FEATURE };
		accountData.currentWorkspaceId = 1;
		stubCurrentAccount(accountData);

		await render(hbs`<ModuleBusinessObjects::Home @model={{this.model}} />`);
		assert.dom('.bo-home-tabs').doesNotExist('Tabs layout should not be rendered');
		assert.dom('.bo-list-container').exists('List container should be rendered');
		assert.dom('.bo-list-container .bo-list-item').exists({ count: 2 }, 'List items should be rendered');
	});

	test('global_bo flag disabled: Normal layout without tabs is rendered', async function (assert) {
		await setupComponent.call(this, false);
		assert.dom('.bo-home-tabs').doesNotExist('Tabs layout should not be rendered');
		assert.dom('.bo-list-container').exists('List container should be rendered');
		assert.dom('.bo-list-container .bo-list-item').exists({ count: 2 }, 'List items should be rendered');
	});
	
});
