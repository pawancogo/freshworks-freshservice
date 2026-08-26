import sinon from 'sinon';

import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { settled } from '@ember/test-helpers';
import { IFRAME_EVENTS } from "freshservice/constants/iframe";
import { DIALOG_TYPE } from 'freshservice/constants/admin/manage-skills';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

module('Unit | Controller | agents-skills/index', function (hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  test('canAssociateSkills returns true only if user has manage_agent_skills privileges and showAssociateButton is true', function (assert) {
    stubCurrentUser({ privileges: [] });
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.currentUser = { hasAbility: sinon.stub().returns(true) };
    controller.showAssociateButton = true;
    assert.true(controller.canAssociateSkills, 'canAssociateSkills is true when both conditions met');

    controller.currentUser.hasAbility.returns(false);
    assert.false(controller.canAssociateSkills, 'canAssociateSkills is false if user lacks ability');

    controller.currentUser.hasAbility.returns(true);
    controller.showAssociateButton = false;
    assert.false(controller.canAssociateSkills, 'canAssociateSkills is false if showAssociateButton is false');
  });

  test('allProficiencyOptions returns translated proficiency options', function (assert) {
    stubCurrentUser({ privileges: ['manage_agent_skills'] });
    let controller = this.owner.lookup('controller:agents-skills/index');
    let options = controller.allProficiencyOptions;
    assert.equal(options.length, 3, 'allProficiencyOptions returns 3 options');
  });

  test('showTopAssociateBtn toggles showAssociateButton', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.showAssociateButton = true;
    controller.showTopAssociateBtn(false);
    assert.false(controller.showAssociateButton, 'Hides associate button');
    controller.showTopAssociateBtn(true);
    assert.true(controller.showAssociateButton, 'Shows associate button');
  });

  test('flashMessageHandler triggers iframe event with correct params', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.iframe = { triggerEvent: sinon.spy() };
    controller.flashMessageHandler('success', 'Skills Updated.');
    assert.ok(controller.iframe.triggerEvent.calledWith([IFRAME_EVENTS.TOASTER_MSG], { type: 'success', message: 'Skills Updated.' }), 'iframe event triggered');
  });

  test('showConfirmDissociateModal triggers iframe event with correct params for inline action', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.iframe = { triggerEvent: sinon.spy() };
    let skills = [{ intent: 'Issue', entities: 'VPN is not working', id: 1234 }];
    controller.showConfirmDissociateModal({ skills, isInlineAction: true, listApi: { refreshList: () => { } } });
    assert.ok(controller.iframe.triggerEvent.calledOnce, 'iframe event triggered');
    let args = controller.iframe.triggerEvent.firstCall.args[1];
    assert.equal(args.modalType, DIALOG_TYPE.SKILL_DISSOCIATE, 'Correct modal type');
    assert.deepEqual(args.selectedSkills, skills, 'Correct skills passed');
  });

  test('showConfirmDissociateModal triggers iframe event with correct params for bulk actions', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.iframe = { triggerEvent: sinon.spy() };
    let skills = [{ intent: 'Issue', entities: 'VPN is not working', id: 1234 }, { intent: 'request', entities: 'Need access for logs monitoring platform', id: 1233 }];
    controller.showConfirmDissociateModal({ skills, isInlineAction: false, listApi: { refreshList: () => { } } });
    assert.ok(controller.iframe.triggerEvent.calledOnce, 'iframe event triggered');
    let args = controller.iframe.triggerEvent.firstCall.args[1];
    assert.equal(args.modalType, DIALOG_TYPE.SKILL_DISSOCIATE, 'Correct modal type');
    assert.deepEqual(args.selectedSkills, skills, 'Correct skills passed');
  });

  test('showConfirmSkillEnableModal triggers iframe event with correct params for inline actions', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.iframe = { triggerEvent: sinon.spy() };
    let skills = [{ id: 1234, enable: false }];
    controller.showConfirmSkillEnableModal({ skills, isInlineAction: true, onCancelConfirmCB: () => { }, listApi: () => { } });
    assert.ok(controller.iframe.triggerEvent.calledOnce, 'iframe event triggered');
    let args = controller.iframe.triggerEvent.firstCall.args[1];
    assert.equal(args.modalType, DIALOG_TYPE.SKILL_ENABLE, 'Correct modal type');
    assert.deepEqual(args.selectedSkills, skills, 'Correct skills passed');
    assert.equal(args.allProficiencyOptions.length, 3, 'Proficiency options passed');
  });

  test('showConfirmSkillEnableModal triggers iframe event with correct params for bulk actions', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.iframe = { triggerEvent: sinon.spy() };
    let skills = [{ id: 1234, enable: false }, { id: 1235, enable: false }];
    controller.showConfirmSkillEnableModal({ skills, isInlineAction: false, onCancelConfirmCB: () => { }, listApi: () => { } });
    assert.ok(controller.iframe.triggerEvent.calledOnce, 'iframe event triggered');
    let args = controller.iframe.triggerEvent.firstCall.args[1];
    assert.equal(args.modalType, DIALOG_TYPE.SKILL_ENABLE, 'Correct modal type');
    assert.deepEqual(args.selectedSkills, skills, 'Correct skills passed');
    assert.equal(args.allProficiencyOptions.length, 3, 'Proficiency options passed');
  });

  test('showAssociateSkillsModal triggers iframe event with correct modal type', function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.iframe = { triggerEvent: sinon.spy() };
    controller.showAssociateSkillsModal();
    assert.ok(controller.iframe.triggerEvent.calledOnce, 'iframe event triggered');
    let args = controller.iframe.triggerEvent.firstCall.args[1];
    assert.equal(args.modalType, DIALOG_TYPE.SKILL_ASSOCIATE, 'Correct modal type');
  });

  test('onUpdateMessageHandler calls correct handler from getUpdatedHandleAction', async function (assert) {
    let controller = this.owner.lookup('controller:agents-skills/index');
    controller.canShowPage = true;
    controller.listApi = { refreshList: sinon.spy() };
    controller.onCancelConfirmCB = sinon.spy();
    // refreshList events
    controller.onUpdateMessageHandler({ updateActionType: 'REFRESH_LIST', data: {} });
    assert.ok(controller.listApi.refreshList.calledOnce, 'REFRESH_LIST handler called with empty payload');

    // tab view change events
    controller.onUpdateMessageHandler({ updateActionType: 'TAB_VIEW_CHANGE', data: { isShow: false } });
    assert.false(controller.canShowPage, 'canShowPage is false after RESET_SKILL_SWITCH_STATE action, with payload isShow: false');

    controller.onUpdateMessageHandler({ updateActionType: 'TAB_VIEW_CHANGE', data: { isShow: true } });
    assert.true(controller.canShowPage, 'canShowPage is true after RESET_SKILL_SWITCH_STATE action, with payload isShow: true');

    // reset skill switch state
    controller.onUpdateMessageHandler({ updateActionType: 'RESET_SKILL_SWITCH_STATE', data: {} });
    assert.ok(controller.onCancelConfirmCB.calledOnce, 'should call onCancelConfirmCB once on RESET_SKILL_SWITCH_STATE action');

    // refresh the view on skills saved
    controller.onUpdateMessageHandler({ updateActionType: 'REFRESH_VIEW_SKILLS_SAVED', data: {} });
    await settled();
    assert.true(controller.canShowPage, 'canShowPage set to true in next run loop');
  });
});
