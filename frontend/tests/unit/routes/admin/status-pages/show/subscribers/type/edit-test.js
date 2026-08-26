import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import EmberObject from '@ember/object';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';

module('Unit | Route | admin/status-pages/show/subscribers/type/edit', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.route = this.owner.lookup('route:admin/status-pages/show/subscribers/type/edit');
		this.sinon = getSinonContext();
		this.route.modelFor = () => ({ id: '88' });
		this.route.router = this.owner.lookup('service:router');
		this.route.store = this.owner.lookup('service:store');
		this.sinon.stub(this.route.router, 'transitionTo');
	});

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('model loads subscriber record from store using status page id', async function (assert) {
		const model = { id: '108' };
		this.sinon.stub(this.route.store, 'findRecord').resolves(model);

		const actual = await this.route.model({ id: '108' });
		assert.strictEqual(actual, model, 'Subscriber model from store is returned');
	});

	test('model transition to subscribers index when record is unavailable', async function (assert) {
		this.sinon.stub(this.route.store, 'findRecord').rejects(new Error('not-found'));
		const transitionToSpy = this.route.router.transitionTo;

		await this.route.model({ id: '999' });

		assert.ok(
			transitionToSpy.calledWith('admin.status-pages.show.subscribers', '88'),
			'Missing subscriber record redirects to subscribers index'
		);
	});

	test('setupController sets statusPage on controller', function (assert) {
		const statusPage = { id: '88' };
		const model = { id: '108' };
		const controller = EmberObject.create();
		this.route.modelFor = () => statusPage;

		this.route.setupController(controller, model);

		assert.strictEqual(controller.statusPage, statusPage, 'Controller is hydrated with the current status page');
		assert.strictEqual(controller.model, model, 'Controller model remains the route model');
	});
});
