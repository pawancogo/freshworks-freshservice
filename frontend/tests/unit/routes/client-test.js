import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

const VIEW_CLIENT_USER = {
	privileges: ['view_workspace']
};

module('Unit | Route | clients', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(VIEW_CLIENT_USER);
		this.currentUser = this.owner.lookup('service:current-user');
	});

	test('MSP_ENV: it exists', function (assert) {
		let route = this.owner.lookup('route:clients');
		assert.ok(route);
	});

	test('MSP_ENV: beforeModel method not transitions to clients.index route with targetName not clients.index', function (assert) {
		let route = this.owner.lookup('route:clients');
		let transitionStub = sinon.stub(route.router, 'transitionTo');

		let transition = {
			targetName: 'clients.view.index',
			to: {
				queryParams: {
					search: 'test',
				},
			},
		};

		route.beforeModel(transition);

		assert.notOk(transitionStub.calledOnce, 'transitionTo was not called');

		transitionStub.restore();
	});

	test('MSP_ENV: beforeModel method transitions to clients.view.index route with queryParams', function (assert) {
		let route = this.owner.lookup('route:clients');
		let transitionStub = sinon.stub(route.router, 'transitionTo');

		let transition = {
			targetName: 'clients.index',
			to: {
				queryParams: {
					search: 'test',
				},
			},
		};

		route.beforeModel(transition);

		assert.ok(transitionStub.calledOnce, 'transitionTo was called once');
		assert.ok(
			transitionStub.calledWith('clients.view.index', {
				queryParams: { search: 'test' },
			}),
			'transitionTo was called with correct arguments'
		);

		transitionStub.restore();
	});

	test('MSP_ENV: beforeModel method transitions to clients.view.index route should be aborted if we dont have privlege', function (assert) {
		let route = this.owner.lookup('route:clients');
		let transitionStub = sinon.stub(route.router, 'transitionTo');

		this.currentUser.privileges = [];

		assert.expect(2);

		let transition = {
			targetName: 'clients.index',
			to: {
				queryParams: {
					search: 'test',
				},
			},
			abort: () => {
				assert.ok('Transition is aborted');
			}
		};

		route.beforeModel(transition);
		assert.ok(
			transitionStub.calledWith('dashboard.index'),
			'transition is aborted was called with correct arguments'
		);

		transitionStub.restore();
	});
});
