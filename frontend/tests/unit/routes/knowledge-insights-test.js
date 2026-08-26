import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import * as setModuleTabObj from 'freshservice/utils/set-module-tab';

module('Unit | Route | knowledge-insights', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount({ features: ['kbase_insights', 'kbase_insights_onboard'], kbaseInsightsPageVisible: true, hasKbaseInsightsConfig: true});
});

	test('it exists', function (assert) {
		let route = this.owner.lookup('route:knowledge-insights.index');
		assert.ok(route);
	});

	test('beforeModel sets module tab if transition.from is present', function (assert) {
		assert.expect(1);

		let route = this.owner.lookup('route:knowledge-insights.index');
		let setModuletabStub = sinon.stub(setModuleTabObj, 'setModuleTab');

		let transition = {
			from: { name: 'from.route' },
			targetName: 'target.route'
		};

		route.beforeModel(transition);

		assert.ok(setModuletabStub.calledWith('target.route'), 'setModuleTab was called with the correct target name');
	});
});
