import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import Service from '@ember/service';
import { resolve } from 'rsvp';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from "freshservice/tests/lib/intl";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

class MOCK_FETCH_SERVICE extends Service {
	request(path, options) {
		this.path = path
		this.options = options

		if (path === 'getting-started/account/save-progress') {
			let response = { success: true };
			return resolve(response);
		}
	}
}

const TEST_ACCOUNT_1 = {
	subscription: {
		account_in_trail: true,
	},
	accountData: {
		im_sandbox: false,
	},
	hasTempFeature() {
		return true;
	},
};

const TEST_SANDBOX_ACCOUNT = {
	subscription: {
		account_in_trail: true,
	},
	accountData: {
		im_sandbox: true,
	},
	hasTempFeature() {
		return true;
	},
};

const TEST_USER = {
	isSignupUser: true,
};

module('Unit | Service | personalized-onboarding', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	test('it exists', function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT_1);
		let service = this.owner.lookup('service:personalized-onboarding');
		assert.ok(service);
	});

	test('it should make request to fetch assignments of change type', function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT_1);
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);

		let service = this.owner.lookup('service:personalized-onboarding');
		let fetchService = this.owner.lookup('service:fetch');
		let params = {
			more_recommendations: {
				popular_integrations: true,
			},
		};
		service.saveOnboardingProgress(params);
		assert.equal(fetchService.path, 'getting-started/account/save-progress');
		assert.equal(fetchService.options.method, 'POST');
	});

	test('toast shown on error of save onboarding api', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT_1);
		let service = this.owner.lookup('service:personalized-onboarding');
		this.server.post('/api/_/getting-started/account/save-progress', {}, 500);

		let params = {
			more_recommendations: {
				popular_integrations: true,
			},
		};
		await service.saveOnboardingProgress(params);
		assert.ok(errorFlash.calledOnce, 'toaster message shown');
	});

	test('toast shown on error if we get false or null in response', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT_1);
		let response = {success: false}
		let service = this.owner.lookup('service:personalized-onboarding');
		this.server.post('/api/_/getting-started/account/save-progress', () => response);

		let params = {
			more_recommendations: {
				popular_integrations: true,
			},
		};
		await service.saveOnboardingProgress(params);
		assert.ok(errorFlash.calledOnce, 'toaster message shown');
	});

	test('isPersonalizedOnboardingEnabled returns true', function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT_1);

		let service = this.owner.lookup('service:personalized-onboarding');
		assert.true(service.isPersonalizedOnboardingEnabled, 'isPersonalizedOnboardingEnabled is true when all conditions are met');
	});

	test('isPersonalizedOnboardingEnabled returns false', function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_SANDBOX_ACCOUNT);
		let service = this.owner.lookup('service:personalized-onboarding');
		assert.false(service.isPersonalizedOnboardingEnabled, 'isPersonalizedOnboardingEnabled is false when im_sandbox is true');
	});
});
