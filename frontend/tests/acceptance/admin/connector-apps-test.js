import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import Service from '@ember/service';
import commonUtils from 'freshservice/utils/common';

const TEST_USER = {
	isAgent: true
};

const BA_TEST_USER = {
	isBusinessAgent: true,
	isAgent: true
}

const NON_AGENT_USER = {
	isAgent: false
}

const TEST_ACCOUNT = {
	features: ['connector_apps'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1
};

const TEST_ACCOUNT_WITHOUT_CONNECTOR_APPS = {
	features: [],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1
};

class MockMarketplaceAdapterService extends Service {
	marketplaceManager;
	static self;

	constructor() {
		super(...arguments);
		this.marketplaceManager = {
			getCollections: this.getCollections
		}
	}

	initializeMarketplaceManager() {
		return;
	}

	getCollections() {
		return {
			apps: self.server.db.marketplaceApps
		}
	}
}

module('Acceptance | admin | connector-apps', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.sinon = getSinonContext();

		await this.store.findAll('workspace');

		this.owner.unregister('service:marketplaceAdapter');
		MockMarketplaceAdapterService.self = this;
		this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);

	});

	test('Allow to visit connector apps page', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit('/admin/connector-apps');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/connector-apps'), 'Connector Apps page was visited as Agent');
	});

	test('Allow to visit connector apps page for business agent', async function (assert) {
		stubCurrentUser(BA_TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		await visit('/admin/connector-apps');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/admin/connector-apps'), 'Connector Apps page was visited as Business Agent');
	});

	test('Do not allow to visit connector apps page if the account does not have feature and current user is not agent', async function (assert) {
		stubCurrentUser(NON_AGENT_USER);
		stubCurrentAccount(TEST_ACCOUNT_WITHOUT_CONNECTOR_APPS);
		this.sinon.stub(commonUtils, "openUrl");
		assert.expect(2);
		try {
			await visit('/admin/connector-apps');
		} catch (e) {
			assert.equal(e.message, 'TransitionAborted');
		}
		assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'Redirect to admin page if account does not have feature');

		this.sinon.restore();
	});

	test('Do not allow to visit connector app show page if the user is not having manage_account access', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		const dangerToasterSpy = spyFlashMessage('danger');
		const router = this.owner.lookup('service:router');
		await visit('/admin/connector-apps/1');
		assert.ok(
			dangerToasterSpy.calledWith(
				this.intl.t('fs.errors.not_allowed')
			),
			'warning message is displayed'
		);
		assert.ok(router.currentURL.includes('/admin/connector-apps'), 'user is redirected to connector apps page');
	});
});
