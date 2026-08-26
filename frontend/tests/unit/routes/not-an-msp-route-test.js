import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module('Unit | Route | NotAnMSPRoute', function(hooks) {
  setupTest(hooks);

	hooks.beforeEach(function () {
		this.router = this.owner.lookup('service:router');
		this.route = this.owner.lookup('route:not-an-msp-route');
	});

	test('MSP_ENV: always redirect to dashboard index if this Route is extended', async function (assert) {
		const transitionToStub = sinon.stub(this.router, 'transitionTo').callsFake(() => {});
		const abortStub = sinon.stub();
		const transition = { abort: abortStub };
		await this.route.beforeModel(transition);
		assert.ok(abortStub.calledOnce, 'Route aborted by default');
		assert.ok(transitionToStub.calledOnce, 'transitionTo was called');
	});
});
