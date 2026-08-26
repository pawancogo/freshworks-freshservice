import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	setupSinonSandbox,
	getSinonContext
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module(
	'Unit | Route | catalog-items/manage-translation',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();
	});

	test('beforeModel abort the transition if user does not have the privilege / feature not enabled', function (assert) {
		let route = this.owner.lookup(
			'route:admin/catalog-items/manage-translation'
		);
		let transition = { abort: this.sinon.stub() };
		route.beforeModel(transition);
		assert.ok(transition.abort.calledOnce, 'Transition aborted');
	});
	}
);
