import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	setupSinonSandbox,
	getSinonContext
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupMirage } from 'ember-cli-mirage/test-support';

module(
	'Unit | Route | Admin | Workschedules',
	function (hooks) {
		setupTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);

		hooks.beforeEach(async function () {
			this.sinon = getSinonContext();
		});

		test('beforeModel abort the transition if user does not have the play god privilege', function (assert) {
			this.route = this.owner.lookup('route:admin/work-schedules');
			let transition = { abort: this.sinon.stub() };
			this.route.beforeModel(transition);
			assert.true(transition.abort.calledOnce, 'Transition aborted');
		});

		test('beforeModel does not abort the transition if user has the play god privilege and work schedule feature', async function (assert) {
			stubCurrentUser({ isPlayGod: true  });
			stubCurrentAccount({ features: ['work_schedule'] });
			this.route = this.owner.lookup('route:admin/work-schedules');
			let transition = { abort: this.sinon.stub() };
			await this.route.beforeModel(transition);
			assert.true(transition.abort.notCalled, 'Transition not aborted');
		});
	}
);
