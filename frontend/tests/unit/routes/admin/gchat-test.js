import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import EmberObject from '@ember/object';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import commonUtils from 'freshservice/utils/common';

const GCHAT_CONVERSATIONAL_FLAG = 'conversational_support_in_gchat_channel';
const GCHAT_EXCEPTION_FLAG = 'exai_gchat_integration_exception';

const GCHAT_ACCESS_TEMP_FEATURES = [GCHAT_CONVERSATIONAL_FLAG, GCHAT_EXCEPTION_FLAG];

const STUB_TRANSITION = {
	abort: () => {
		/* no-op */
	},
};

const ADMIN_USER = {
	privileges: ['admin_tasks'],
};

module('Unit | Route | admin/gchat', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({
			temp_features: GCHAT_ACCESS_TEMP_FEATURES,
		});
		stubCurrentUser(ADMIN_USER);
		this.route = this.owner.lookup('route:admin/gchat');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentUser = this.owner.lookup('service:current-user');
		this.route.set('transitionTo', () => {
			/* no-op */
		});
		this.sinon = getSinonContext();
		this.mockGchatController = EmberObject.create({});
		this.route.controllerFor = this.sinon.stub().returns(this.mockGchatController);
	});

	test('it should allow users with admin privilege', async function (assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');

		this.currentUser.privileges = [];
		await this.route.beforeModel(STUB_TRANSITION);
		assert.ok(abortSpy.called, 'it should abort the route');

		abortSpy.reset();
		this.currentUser.privileges = ['admin_tasks'];
		this.currentAccount.set('temp_features', GCHAT_ACCESS_TEMP_FEATURES);
		await this.route.beforeModel(STUB_TRANSITION);
		assert.notOk(abortSpy.called, 'it should not abort the route');
	});

	test('it should redirect to admin home when GChat temp features are missing', async function (assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentAccount.set('temp_features', []);
		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(abortSpy.calledOnce, 'it should abort the route');
		assert.equal(commonUtils.openUrl.callCount, 1, 'openUrl invoked once');
		assert.ok(
			commonUtils.openUrl.calledWith('admin_home'),
			'it should redirect to admin home when both flags are absent'
		);
	});

	test('it should redirect to admin home when only conversational_support_in_gchat_channel is set', async function (assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentAccount.set('temp_features', [GCHAT_CONVERSATIONAL_FLAG]);
		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(abortSpy.calledOnce, 'it should abort the route');
		assert.equal(commonUtils.openUrl.callCount, 1, 'openUrl invoked once');
		assert.ok(
			commonUtils.openUrl.calledWith('admin_home'),
			'it should redirect when exai_gchat_integration_exception is absent'
		);
	});

	test('it should redirect to admin home when only exai_gchat_integration_exception is set', async function (assert) {
		const abortSpy = this.sinon.stub(STUB_TRANSITION, 'abort');
		this.sinon.stub(commonUtils, 'openUrl');

		this.currentAccount.set('temp_features', [GCHAT_EXCEPTION_FLAG]);
		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(abortSpy.calledOnce, 'it should abort the route');
		assert.equal(commonUtils.openUrl.callCount, 1, 'openUrl invoked once');
		assert.ok(
			commonUtils.openUrl.calledWith('admin_home'),
			'it should redirect when conversational_support_in_gchat_channel is absent'
		);
	});

	test('it should redirect to gchat/install route when gchat not installed', async function (assert) {
		this.server.get('api/_/gchat', { installed: false });
		const transitionToStub = this.sinon.stub(this.route, 'transitionTo');

		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(
			transitionToStub.calledOnceWithExactly('admin.gchat.install'),
			'it should redirect route to admin/gchat/install'
		);
		assert.ok(this.route.controllerFor.calledWith('admin.gchat'));
		assert.deepEqual(this.mockGchatController.get('model'), { installed: false });
	});

	test('it should redirect to gchat/settings route when gchat installed', async function (assert) {
		this.server.get('api/_/gchat', { installed: true });
		const transitionToStub = this.sinon.stub(this.route, 'transitionTo');

		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(
			transitionToStub.calledOnceWithExactly('admin.gchat.settings'),
			'it should redirect route to admin/gchat/settings'
		);
		assert.ok(this.route.controllerFor.calledWith('admin.gchat'));
		assert.deepEqual(this.mockGchatController.get('model'), { installed: true });
	});

	test('it should throw error message for 500 response', async function (assert) {
		const dangerFlash = spyFlashMessage('danger');
		this.server.get('api/_/gchat', {}, 500);

		await this.route.beforeModel(STUB_TRANSITION);

		assert.ok(
			dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			'it should display "something went wrong" toast message'
		);
	});
});
