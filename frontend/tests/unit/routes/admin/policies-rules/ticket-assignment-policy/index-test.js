import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	setupSinonSandbox,
	getSinonContext
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module(
	'Unit | Route | Ticket Assignment Policy | index',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount({
				features: ['route_iq'],
			})
			this.route = this.owner.lookup(
				'route:admin/policies-rules/ticket-assignment-policy/index'
			);
			this.sinon = getSinonContext();
			this.route.transitionTo = this.sinon.stub();
		});

		test('beforeModel abort the transition if user does not have the privilege', function (assert) {
			let transition = { abort: this.sinon.stub() };
			this.route.beforeModel(transition);
			assert.ok(transition.abort.calledOnce, 'Transition aborted');
		});
	}
);
