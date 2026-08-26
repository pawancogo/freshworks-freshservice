import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';

module('Unit | Route | admin/freddy-features/field-suggester', function(hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.route = this.owner.lookup('route:admin/freddy-features/field-suggester');
		this.currentAccount = this.owner.lookup('service:current-account');
	});

	test('it exists', function(assert) {
		assert.ok(this.route, 'The route exists');
	});

	test('it transitions to admin.freddy-features if TFS_V2_FLAG is enabled', function (assert) {
		assert.expect(1);
		set(this.currentAccount, 'accountData.temp_features', {
			mee_tfs_v2_ui_erm: true
		});

		this.route.transitionTo = function (routeName) {
			assert.strictEqual(routeName, 'admin.freddy-features', 'Transitions to the correct route');
		};

		this.route.beforeModel();
	});

	test('it does not transition if TFS_V2_FLAG is not enabled', function (assert) {
		assert.expect(1);

		set(this.currentAccount, 'accountData.temp_features', {
			mee_tfs_v2_ui_erm: false
		});

		this.route.transitionTo = function () {
			assert.notOk(true, 'This should not be called'); // This will fail the test if called
		};

		this.route.beforeModel();

		assert.ok(true, 'No transition occurred');
	});
});
