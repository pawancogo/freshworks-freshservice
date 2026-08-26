import { module, test } from 'qunit';
import EmberObject from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const STUB_ACCOUNT = {
	temp_features: [],
};

const transition = {
	abort: () => {},
	to: {
		name: 'admin.marketplace.apps',
	},
	intent: {
		url: 'https://freshworld-hydra6.freshgenie.com/a/admin/marketplace/gallery/rd/integations/new/slack',
	},
};

const mockData = {
	uninstall_in_progress: false,
};

const LOCALE = 'en';
const LOCALE_TRANSLATIONS = {
	fs: {
		marketplace: {
			errors: {
				invalidAttr: 'invalid attribute',
			},
		},
	},
};

module('Unit | Route | admin/marketplace/apps', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	let sinon;

	hooks.beforeEach(function () {
		stubCurrentAccount(STUB_ACCOUNT);
		this.route = this.owner.lookup('route:admin/marketplace/apps');
		this.router = this.owner.lookup('service:router');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.route.set('router', {
			transitionTo: () => {},
		});
		sinon = getSinonContext();
	});

	hooks.after(function () {
		this.owner.destroy('route:admin/marketplace/apps');
		this.owner.destroy('router:main');
		this.owner.destroy('service:current-account');
	});

	test('check route exists', function (assert) {
		assert.ok(this.route);
	});

	test('beforeModel hook: should allow the user to access without any features', async function (assert) {
		this.server.put(`api/_/gallery_v2_prerequisites/update_cache`, {}, 200);
		this.currentAccount.temp_features = [];
		const abortSpy = sinon.stub(transition, 'abort');
		await this.route.beforeModel(transition);
		assert.ok(abortSpy.notCalled, 'Route is not aborted');
	});

	test('setupController should set the controller model', function (assert) {
		this.route.model({}, transition);
		let controller = EmberObject.create();
		this.route.setupController(controller, mockData);
		assert.equal(controller.frameUrl, '/integations/new/slack', 'Redirect url for oauth native apps is set properly');
		assert.deepEqual(controller.get('model'), mockData, 'The controller model should set correctly with mock data');
	});

	test('resetController should reset the controller model', function (assert) {
		let controller = EmberObject.create();
		controller = {
			removeListners: () => {
				this.listeners = [];
			},
		};
		this.route.resetController(controller);
		assert.equal(controller.frameUrl, null, 'Controller should be reset');
	});

	test('Danger flash message should be shown when queryparams are invalid', async function (assert) {
		this.intl.setLocale(LOCALE);
		this.intl.addTranslations(LOCALE, LOCALE_TRANSLATIONS);
		const dangerFlash = spyFlashMessage('danger');
		this.route.afterModel(
			{},
			{ to: { queryParams: { err_msg: 'invalidAttr' } } }
		);
		assert.ok(dangerFlash.calledWith(this.intl.t('fs.marketplace.errors.invalidAttr')), 'it should danger toast message');
	});
});
