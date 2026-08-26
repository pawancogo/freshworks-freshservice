import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';


module('Unit | Route | article-version', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.store = this.owner.lookup('service:store');
	});

	test('it exists', function (assert) {
		let route = this.owner.lookup('route:solutions.articles.versions');
		assert.ok(route);
	});

	test('check before Model not abort scenario', async function (assert) {
		stubCurrentAccount({ temp_features: [] });
		const transitionToSpy = sinon.spy();
		let route = this.owner.lookup('route:solutions.articles.versions');

		let isAbortCalled = false;
		const transition = {
			abort: () => {
				isAbortCalled = true;
			},
			to: {
				params: {
					article_id: 1
				}
			}
		};
		sinon.stub(route, 'transitionTo').value(transitionToSpy);
		await route.beforeModel(transition);
		assert.true(isAbortCalled, 'Route is not aborted when required priveleges and features are present');
	});

	test('check model fetching article and article version', function (assert) {
		let route = this.owner.lookup('route:solutions.articles.versions');

		let params = {
			article_id: 1,
			version_id: 2
		};
		let pirModel = route.model(params);
		assert.ok(pirModel, 'model is not null');
	})

	test('check error handling in model hook', async function (assert) {
		const dangerToasterSpy = spyFlashMessage('danger');
		const transitionToSpy = sinon.spy();

		let route = this.owner.lookup('route:solutions.articles.versions');
		let params = {
			article_id: 1,
			version_id: 2
		};

		sinon.stub(this.store, 'findRecord').callsFake(() => {
			return Promise.reject(new Error('Record not found'));
		});
		sinon.stub(route, 'transitionTo').value(transitionToSpy);


		await route.model(params);

		assert.ok(dangerToasterSpy.calledOnce, 'should display error toast message');
	})

	test('resetController clears version_id when exiting', function (assert) {
		let route = this.owner.lookup('route:solutions.articles.versions');

		const controller = {
			version_id: '123',
			set(key, value) {
				this[key] = value;
			}
		};

		route.resetController(controller, true);
		assert.strictEqual(
			controller.version_id,
			null,
			'version_id should be null when exiting the route'
		);
		controller.version_id = '123';
		route.resetController(controller, false);
		assert.strictEqual(
			controller.version_id,
			'123',
			'version_id should not be cleared when not exiting the route'
		);
	});
});
