import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setProperties } from '@ember/object';

module('Unit | Route | admin/discovery-hub/index', function (hooks) {
    setupTest(hooks);
    setupSinonSandbox(hooks);

    let sinon;

    hooks.beforeEach(function () {
        stubCurrentAccount();
        sinon = getSinonContext();
        setProperties(this, {
            route: this.owner.lookup('route:admin/discovery-hub/index'),
            currentAccount: this.owner.lookup('service:current-account')
        })
    });

	test('it exists', function (assert) {
		assert.ok(this.route);
	});

	test('beforeModel hook: should abort the transition if user is not authorised to access this route', async function (assert) {
		this.currentAccount.temp_features = [];
		const transitionObj = { abort: sinon.spy() };
		await this.route.beforeModel(transitionObj);
		assert.ok(transitionObj.abort.calledOnce, 'Transition was aborted');
	});
});
