import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Controller | Problems | Show', function(hooks) {

	setupTest(hooks);

	hooks.beforeEach(function() {
		this.controller = this.owner.lookup('controller:problems/show');
	});

	test('it exists', function(assert) {
		assert.ok(this.controller);
	});

	test('it resetController', function(assert) {
		this.controller.set('current_tab', 'details');

		this.controller.resetController(this.controller, true);

		assert.equal(this.controller.current_tab, null, 'Reset Controller triggered');

		this.controller.set('current_tab', 'details');

		this.controller.resetController(this.controller, false);

		assert.equal(this.controller.current_tab, 'details', 'Reset Controller not resetting value');	
	})

});
