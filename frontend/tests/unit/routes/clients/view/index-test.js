import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

module('Unit | Route | clients/view/index', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs: {
			errors: {
				not_allowed: 'You are not allowed to access this page!',
			},
		},
	});

	hooks.beforeEach(async function () {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
	});

	hooks.afterEach(function () {
		this.owner.destroy('route:clients/view/index');
		this.owner.destroy('service:router');
	});

	test('it exists', function (assert) {
		this.route = this.owner.lookup('route:clients/view/index');
		assert.ok(this.route);
	});

	test('should redirect to home page, if msp is not enabled', async function (assert) {
		assert.expect(3);
		let transition = {
			abort: this.sinon.spy(),
			targetName: 'clients.details',
		};

		this.route = this.owner.lookup('route:clients/view/index');
		this.sinon.stub(this.router, 'transitionTo');
		let flashMessageSpy = spyFlashMessage('danger');

		await this.route.beforeModel(transition);

		assert.ok(transition.abort.calledOnce, 'transition aborted');
		assert.ok(
			flashMessageSpy.calledWith(this.intl.t('fs.errors.not_allowed')),
			'flash message displayed'
		);
		assert.ok(
			this.router.transitionTo.calledWith('dashboard.index'),
			'redirected to dashboard.index'
		);
	});
});
