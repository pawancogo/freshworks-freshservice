import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';


const STUB_TRANSITION = {
  abort: () => {/*Do Nothing*/}
}

module('Unit | Route | admin/freddy-configs/index', function(hooks) {
  setupTest(hooks);
	setupSinonSandbox(hooks);

  let sinon;

	hooks.beforeEach(function () {
    this.route = this.owner.lookup('route:admin/freddy-configs/index');
    this.route.set('transitionTo', () => {/*Do Nothing*/});
    sinon = getSinonContext();
  });

  test('it exists', function(assert) {
    assert.ok(this.route);
  });

  test('beforeModel hook: should redirect to admin/freddy-features route', async function(assert) {
    const abortSpy = sinon.stub(STUB_TRANSITION, 'abort');
		const transitionToStub = sinon.stub(this.route, 'transitionTo');
    await this.route.beforeModel(STUB_TRANSITION);
    assert.ok(abortSpy.calledOnce, 'transition aborted');
		assert.ok(transitionToStub.calledOnceWithExactly('admin.freddy-features'), 'route redirected to admin/freddy-features')
  });
});
