import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from "sinon";

module('Unit | Controller | post-incident-reports', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	// Replace this with your real tests.
	test('it exists', function (assert) {
		let controller = this.owner.lookup('controller:post-incident-reports');
		assert.ok(controller);
	});

	test('updateIndexPage should transitionTo to route', function (assert) {
		let controller = this.owner.lookup('controller:post-incident-reports');
		let routerService = this.owner.lookup('service:router');
		const transitionToSpy = sinon.spy();
		const queryParams = {
			page: '1',
			per_page: '30',
			order_by: 'subject',
			order_type: 'asc'
		};

		sinon.stub(routerService, 'transitionTo').value(transitionToSpy);

		controller.updateIndexPage(queryParams);

		assert.ok(routerService.transitionTo.calledWith({ queryParams }), "PIR List page re-rendered after calling update index page");
	});
});
