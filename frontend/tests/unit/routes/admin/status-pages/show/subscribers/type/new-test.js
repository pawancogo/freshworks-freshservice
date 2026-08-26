import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import EmberObject from '@ember/object';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';

module('Unit | Route | admin/status-pages/show/subscribers/type/new', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.route = this.owner.lookup('route:admin/status-pages/show/subscribers/type/new');
		this.sinon = getSinonContext();
		this.route.store = this.owner.lookup('service:store');
		this.route.router = this.owner.lookup('service:router');
		this.statusPage = { id: '99' };
		this.typeRouteModel = { type: 'subscriber', subscriberRecordModelName: 'subscriber' };
		this.route.modelFor = (routeName) => {
			if (routeName === 'admin.status-pages.show.subscribers.type') {
				return this.typeRouteModel;
			}
			if (routeName === 'admin.status-pages.show') {
				return this.statusPage;
			}
			return null;
		};
		this.route.paramsFor = () => ({});
	});

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('model returns a new subscriber record', function (assert) {
		const model = this.route.model();
		assert.ok(model.isNew, 'Route model initializes a new unsaved subscriber');
	});

	test('setupController sets status page and stakeholder flag from route type', function (assert) {
		const controller = EmberObject.create();
		this.typeRouteModel = { type: 'stakeholder', subscriberRecordModelName: 'subscriber' };

		const model = this.route.model();
		this.route.setupController(controller, model);

		assert.strictEqual(controller.statusPage, this.statusPage, 'Controller is hydrated with status page');
		assert.true(model.isStakeholder, 'Stakeholder type sets model.isStakeholder to true');
	});

	test('deactivate unloads new subscriber record', function (assert) {
		const model = this.route.model();
		const unloadSpy = this.sinon.spy(this.route.store, 'unloadRecord');
		this.route.modelFor = (routeName) => {
			if (routeName === 'admin.status-pages.show.subscribers.type.new') {
				return model;
			}
			return this.typeRouteModel;
		};

		this.route.deactivate();

		assert.ok(
			unloadSpy.calledWith(model),
			'New, unsaved model is unloaded on deactivate'
		);
	});

	test('deactivate skips unload for persisted subscriber record', function (assert) {
		const persistedModel = { isNew: false };
		const unloadSpy = this.sinon.spy(this.route.store, 'unloadRecord');
		this.route.modelFor = (routeName) => {
			if (routeName === 'admin.status-pages.show.subscribers.type.new') {
				return persistedModel;
			}
			return this.typeRouteModel;
		};

		this.route.deactivate();

		assert.notOk(unloadSpy.called, 'Persisted models are not unloaded');
	});
});
