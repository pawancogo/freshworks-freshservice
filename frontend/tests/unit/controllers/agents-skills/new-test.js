import sinon from 'sinon';

import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { IFRAME_EVENTS } from "freshservice/constants/iframe";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

module('Unit | Controller | agents-skills/associate', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  test('onUpdateMessageHandler calls correct handler from getUpdatedHandleAction', async function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/associate');
    controller.isModalOpen = false;

    controller.onUpdateMessageHandler({ updateActionType: 'PAGE_TOGGLE', data: { isShow: true } });
    assert.true(controller.isModalOpen, 'isModalOpen is true after PAGE_TOGGLE action, with payload isShow: true');

    // new page toggle state changes
    controller.onUpdateMessageHandler({ updateActionType: 'PAGE_TOGGLE', data: { isShow: false } });
    assert.false(controller.isModalOpen, 'isModalOpen is false after PAGE_TOGGLE action, with payload isShow: false');
  });


  test('CLOSE triggers iframe event should be called on closeModel', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/associate');
    controller.iframe = { triggerEvent: sinon.spy() };
    controller.closeModal();
    assert.ok(controller.iframe.triggerEvent.calledOnce, 'iframe event triggered');
    assert.ok(controller.iframe.triggerEvent.calledWith([IFRAME_EVENTS.CLOSE], {}), 'iframe event triggered');
  });

  test('flashMessageHandler triggers iframe event with correct params', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/associate');
    controller.iframe = { triggerEvent: sinon.spy() };
    controller.flashMessageHandler('success', 'Skills saved.');
    assert.ok(controller.iframe.triggerEvent.calledWith([IFRAME_EVENTS.TOASTER_MSG], { type: 'success', message: 'Skills saved.' }), 'iframe event triggered');
  });

  test('afterAssociateSkillsSuccess triggers iframe event with SKILLS_SAVED_SUCCESS actionType', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/associate');
    controller.iframe = { triggerEvent: sinon.spy() };
    controller.afterAssociateSkillsSuccess();
    assert.ok(controller.iframe.triggerEvent.calledWith([IFRAME_EVENTS.CLOSE], { actionType: 'SKILLS_SAVED_SUCCESS' }), 'iframe event triggered');
  });
});
