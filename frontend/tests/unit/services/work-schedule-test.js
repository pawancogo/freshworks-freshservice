import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
const ROUTER_STUB = {
  params: {
    schedule_id: 2
  }
};
module('Unit | Service | work-schedule', function (hooks) {
  setupTest(hooks);
  hooks.beforeEach(function () {
    let router = this.owner.lookup("router:main");
    router.currentRoute = ROUTER_STUB;
    router.setupRouter();
  });

  test('it verifies router method', function (assert) {
    let service = this.owner.lookup('service:work-schedule');
    let workScheduleId = service.getWorkScheduleId();
    assert.equal(workScheduleId, 2);
  });
});
