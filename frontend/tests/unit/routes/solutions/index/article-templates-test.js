import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Unit | Route | solutions/index/article-templates', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
	});

	test('should resolve article templates route instance', function (assert) {
		const route = this.owner.lookup('route:solutions/index/article-templates');
		assert.ok(route, 'should resolve article templates route instance');
	});

	test('beforeModel redirects to all_articles when mee_article_templates feature is not enabled', function (assert) {
		stubCurrentAccount({ temp_features: [] });

		const route = this.owner.lookup('route:solutions/index/article-templates');
		route.transitionTo = this.sinon.stub();

		route.beforeModel();

		assert.ok(
			route.transitionTo.calledWith('solutions.index.all_articles', 'all_articles'),
			'Redirects to all_articles when feature is not enabled'
		);
	});

	test('beforeModel does not redirect when mee_article_templates feature is enabled', function (assert) {
		stubCurrentAccount({ temp_features: ['mee_article_templates'] });

		const route = this.owner.lookup('route:solutions/index/article-templates');
		route.transitionTo = this.sinon.stub();

		route.beforeModel();

		assert.ok(route.transitionTo.notCalled, 'Does not redirect when feature is enabled');
	});
});
