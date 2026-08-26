import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | Employees | Onboarding | View | Show', function(hooks) {

	setupTest(hooks);

	test('it exists', function(assert) {
		let controller = this.owner.lookup('controller:employees/onboarding/view/show');
		assert.ok(controller);
	});

});
