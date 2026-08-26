import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Unit | Route | solutions/index/trash', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
	});

	test('[test-id: 61803559] beforeModel redirects and shows danger flash when temp feature is not enabled', function (assert) {
		stubCurrentAccount({ temp_features: [] });
		stubCurrentUser({ privileges: ['delete_solution', 'manage_solutions'] });
		const dangerFlash = spyFlashMessage('danger');

		this.route = this.owner.lookup('route:solutions/index/trash');
		this.route.transitionTo = this.sinon.stub();

		this.route.beforeModel();

		assert.ok(dangerFlash.calledOnce, 'Danger flash shown');
		assert.ok(
			this.route.transitionTo.calledWith('solutions.index.all_articles', 'all_articles'),
			'Redirects to all_articles'
		);
	});

	test('[test-id: 61803559] beforeModel redirects and shows danger flash when user lacks view_solutions', function (assert) {
		stubCurrentAccount({ temp_features: ['er_solution_soft_delete'] });
		stubCurrentUser({ privileges: [] });
		const dangerFlash = spyFlashMessage('danger');

		this.route = this.owner.lookup('route:solutions/index/trash');
		this.route.transitionTo = this.sinon.stub();

		this.route.beforeModel();

		assert.ok(dangerFlash.calledOnce, 'Danger flash shown');
		assert.ok(
			this.route.transitionTo.calledWith('solutions.index.all_articles', 'all_articles'),
			'Redirects to all_articles'
		);
	});

	test('[test-id: 61803559] beforeModel does not redirect when feature and view_solutions are present', function (assert) {
		stubCurrentAccount({ temp_features: ['er_solution_soft_delete'] });
		stubCurrentUser({ privileges: ['view_solutions'] });

		this.route = this.owner.lookup('route:solutions/index/trash');
		this.route.transitionTo = this.sinon.stub();

		this.route = this.owner.lookup('route:solutions/index/trash');
		this.route.transitionTo = this.sinon.stub();

		this.route.beforeModel();

		assert.ok(this.route.transitionTo.notCalled, 'Does not redirect');
	});
});
