import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_ACCOUNT = {
	temp_features: ['itom_sp_asm'],
};

module('Unit | Route | admin/status-pages/show/subscribers/type', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(TEST_ACCOUNT);
		this.route = this.owner.lookup('route:admin/status-pages/show/subscribers/type');
		this.sinon = getSinonContext();
		this.route.modelFor = () => ({ id: '77' });
		this.route.paramsFor = () => ({ type: 'subscriber' });
		this.route.router = this.owner.lookup('service:router');
		this.sinon.stub(this.route.router, 'transitionTo');
	});

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('beforeModel creates select-all record for allowed subscriber types', function (assert) {
		const store = this.owner.lookup('service:store');
		const transitionToSpy = this.route.router.transitionTo;

		this.route.beforeModel({ to: { parent: { params: {} } } });
		assert.notOk(transitionToSpy.called);
		assert.ok(store.peekRecord('status-service', '-1'), 'select-all status-service is created');
	});

	test('beforeModel redirects when asm temp feature is unavailable', function (assert) {
		this.owner.lookup('service:current-account').temp_features = [];
		const transitionToSpy = this.route.router.transitionTo;

		this.route.beforeModel({ to: { parent: { params: {} } } });

		assert.ok(
			transitionToSpy.calledWith('admin.status-pages.show.subscribers', '77'),
			'Route redirects to subscribers index when ASM feature is not available'
		);
	});

	test('beforeModel redirects when route type is not supported', function (assert) {
		const transitionToSpy = this.route.router.transitionTo;
		this.route.paramsFor = () => ({ type: 'unsupported-type' });

		this.route.beforeModel({ to: { parent: { params: {} } } });

		assert.ok(
			transitionToSpy.calledWith('admin.status-pages.show.subscribers', '77'),
			'Route redirects to subscribers index for unsupported type'
		);
	});
});
