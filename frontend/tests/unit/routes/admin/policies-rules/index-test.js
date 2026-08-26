import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	setupSinonSandbox,
	getSinonContext
} from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module(
	'Unit | Route | Policies-Rules',
	function (hooks) {
		setupTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount({
				temp_features: ['itsm_policy_grouping'],
			});
			this.route = this.owner.lookup(
				'route:admin/policies-rules/index'
			);
			this.sinon = getSinonContext();
			this.route.transitionTo = this.sinon.stub();
			this.workspaces = this.owner.lookup('service:workspaces');
			this.workspaces.getCurrentUserWorkspaces = () => ([{ id: 8 }])
		});

		test('beforeModel abort the transition if user does not have the privilege / feature not enabled', function (assert) {
			let transition = { abort: this.sinon.stub() };
			this.route.beforeModel(transition);
			assert.ok(transition.abort.calledOnce, 'Transition aborted');
		});
	}
);
