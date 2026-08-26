import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import {getContext, render, settled} from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { set, setProperties } from '@ember/object';
import TimeUtil from 'freshservice/utils/time-util';
import Service from '@ember/service';
import moment from 'moment';
import { A } from '@ember/array';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import SummaryComponent from 'freshservice/tests/pages/components/module-problems/details/summary';
import {stubCurrentAccount} from "freshservice/tests/lib/stub-current-account";

async function renderComponent(args = {}) {
  setProperties(getContext(), args);
  await render(hbs`<ModuleProblems::Details::Summary
      @model = {{this.model}}
      @editPermission={{this.canEditProblem}}
  />`);
}

module('Integration | Component | module-problems/details/summary', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.moment = this.owner.lookup('service:moment');
    this.server.loadFixtures('problems');
    this.server.loadFixtures('requesters');
    this.canEditProblem = true;
  });

  hooks.after(function () {
    this.owner.destroy('service:current-user');
  });

  test('Should load component and other basic details', async function (assert) {
    this.moduleFields = this.owner.lookup('service:module-fields');
    await this.moduleFields.fetchModuleFields.perform('problem');

    this.model = await this.store.findRecord('problem', 1, { include: 'requester' });

    await renderComponent();
    // rendering of summary component
    assert.ok(SummaryComponent.summaryExists);
    // checking status name
    assert.equal(SummaryComponent.statusName, this.model.summaryStatus.name);
    //  checking priority with colour
    assert.equal(SummaryComponent.priorityName, this.model.priorityName);
    // Commenting this as Common colors are not loaded in test environment
    // Will be fixing this with https://freshworks.freshrelease.com/ws/FS/tasks/FS-150884
    // assert.equal(getComputedStyle(document.querySelector('.priority-color')).backgroundColor, 'rgb(0, 100, 69)')

    // checking due by
    assert.equal(SummaryComponent.resolutionDueValue, `${this.intl.t('fs.common.time_related_by')} ${moment(this.model.dueBy).format('ddd, D MMM YYYY, h:mm A')}`);

    let now = this.moment.moment();
    let dueTimeDate = this.moment.moment(this.model.dueBy);
    let timeDiff = now > dueTimeDate ? `- ${TimeUtil.getShorthandTimeDiff(dueTimeDate, now)}` : TimeUtil.getShorthandTimeDiff(now, dueTimeDate)
    assert.equal((SummaryComponent.clockValue + ' '), timeDiff);

    // checking known issue
    assert.equal(SummaryComponent.knownIssueText, this.intl.t("fs.problems.mark_as_known_issue"));
    assert.ok(SummaryComponent.knowIssueButtonExists);
    assert.notOk(SummaryComponent.knownIssueInputChecked)
  });

  test('Should set known error as checked', async function (assert) {

    set(this, 'model', await this.store.findRecord('problem', 2, { include: 'requester' }));

    await renderComponent();

    // checking known issue
    assert.equal(SummaryComponent.knownIssueText, this.intl.t("fs.problems.mark_as_known_issue"));
    assert.ok(SummaryComponent.knowIssueButtonExists);
    assert.ok(SummaryComponent.knownIssueInputChecked)
  });

  test('Should set known error as true on toggle switch', async function (assert) {

    this.model = await this.store.findRecord('problem', 1, { include: 'requester' });

    await renderComponent();

    // checking known issue
    assert.equal(SummaryComponent.knownIssueText, this.intl.t("fs.problems.mark_as_known_issue"));
    assert.ok(SummaryComponent.knowIssueButtonExists);
    assert.notOk(SummaryComponent.knownIssueInputChecked);

    await SummaryComponent.knowIssueButton();

    assert.ok(SummaryComponent.knownIssueInputChecked)
  });

  test('Should set known error toggle switch as disabled', async function (assert) {

    this.model = await this.store.findRecord('problem', 1, { include: 'requester' });

    this.canEditProblem = false;

    await renderComponent();

    // checking known issue
    assert.equal(SummaryComponent.knownIssueText, this.intl.t("fs.problems.mark_as_known_issue"));
    assert.ok(SummaryComponent.knowIssueButtonExists);
    assert.notOk(SummaryComponent.knownIssueInputChecked);
    assert.ok(SummaryComponent.isKnownIssueDisabled)
  });

  test('Should throw 500 on toggle switch failure', async function (assert) {

    this.model = await this.store.findRecord('problem', 500, { include: 'requester' });
    this.canEditProblem = true;

    await renderComponent();

    let dangerFlash = spyFlashMessage('danger');

    // checking known issue
    assert.equal(SummaryComponent.knownIssueText, this.intl.t("fs.problems.mark_as_known_issue"));
    assert.ok(SummaryComponent.knowIssueButtonExists);
    assert.notOk(SummaryComponent.knownIssueInputChecked);

    await SummaryComponent.knowIssueButton();
    assert.ok(dangerFlash.calledOnce);
    assert.notOk(SummaryComponent.knownIssueInputChecked)
  });

  test('should show resolution due by in the details summary if problem sla policy is enabled and user should be able to update it', async function (assert) {
    this.moduleFields = this.owner.lookup('service:module-fields');
    await this.moduleFields.fetchModuleFields.perform('problem');

    const successFlash = spyFlashMessage('success');
    stubCurrentAccount({isProblemSlaPolicyEnabled: true});
    const problem = this.server.create('problem', 'withStats', 'withRequester');
    const problemModel = await this.store.findRecord('problem', problem.id, {include: 'requester,stats'});
    await renderComponent({
      model: problemModel,
      currentEntity: problemModel.toJSON(),
    });

    const currentDueBy = problemModel.dueBy;

    assert.ok(SummaryComponent.resolutionDueByExists, 'Due by date is shown');
    assert.equal(SummaryComponent.resolutionDueValue, `${this.intl.t('fs.common.time_related_by')} ${moment(problemModel.dueBy).format('ddd, D MMM YYYY, h:mm A')}`);
    assert.ok(SummaryComponent.editDueByBtnExists, 'Due by date is editable');

    assert.notOk(SummaryComponent.resolutionTimeTakenExists, 'Resolution time taken is not shown');
    assert.notOk(SummaryComponent.resolutionTimeStatusExists, 'Resolution time status is not shown');

    await SummaryComponent.clickEditDueBy();
    await SummaryComponent.setDueByToTmrw();

    await settled();

    assert.ok(successFlash.calledOnceWithExactly(this.intl.t('fs.problems.details.due_by_success')), 'Success message is shown');

    const dueByAfterUpdate = this.store.peekRecord('problem', problem.id).dueBy;

    assert.notEqual(dueByAfterUpdate, currentDueBy, 'Due by date is updated');
  });

  test('should show Due By in the details summary even if problem sla policy is disabled but do not show edit button', async function (assert) {
    stubCurrentAccount({isProblemSlaPolicyEnabled: false});
    const problem = this.server.create('problem', 'withStats', 'withRequester');
    const problemModel = await this.store.findRecord('problem', problem.id, {include: 'requester,stats'});
    await renderComponent({
      model: problemModel,
      currentEntity: problemModel.toJSON(),
    });

    assert.ok(SummaryComponent.resolutionDueByExists, 'Due by date is not shown');
    assert.notOk(SummaryComponent.editDueByBtnExists, 'Due by date is not editable');
  });

  test('should not show due by details in the summary but show resolution time taken and status if problem is closed', async function (assert) {
    stubCurrentAccount({isProblemSlaPolicyEnabled: true});
    const problem = this.server.create('problem', 'withStats', 'withRequester', 'asCompleted');
    const problemModel = await this.store.findRecord('problem', problem.id, {include: 'requester,stats'});
    await renderComponent({
      model: problemModel,
      currentEntity: problemModel.toJSON(),
    });

    assert.notOk(SummaryComponent.resolutionDueByExists, 'Due by date is not shown');
    assert.notOk(SummaryComponent.editDueByBtnExists, 'Due by date is not editable');
    assert.ok(SummaryComponent.resolutionTimeTakenExists, 'Resolution time taken is shown');
    assert.ok(SummaryComponent.resolutionTimeStatusExists, 'Resolution time status is shown');
  });

  test('should show resolution status as late when the problem is closed after dueBy', async function (assert) {
    stubCurrentAccount({isProblemSlaPolicyEnabled: true});
    const problem = this.server.create('problem', 'withRequester', 'asCompleted', 'withStatsLate');
    const problemModel = await this.store.findRecord('problem', problem.id, {include: 'requester,stats'});
    await renderComponent({
      model: problemModel,
      currentEntity: problemModel.toJSON(),
    });

    assert.equal(SummaryComponent.resolutionTimeStatusText, `(${this.intl.t('fs.tickets.details.late')})`, 'Resolution time status is late');
  });

  test('Should show SLA Paused if the problem status sla timer is off and the problem is not closed', async function (assert) {
    this.server.fieldsConfig = {
      overrideFieldConfig: {
        status: { choices: [{ id: 2, value: 'Change Requested', sla_timer: 'off' }] }
      }
    }

    this.moduleFields = this.owner.lookup('service:module-fields');
    await this.moduleFields.fetchModuleFields.perform('problem');

    stubCurrentAccount({ isProblemSlaPolicyEnabled: true });

    const problem = this.server.create('problem', 'withRequester', 'withStatsPaused', {
      summary_status: {
        id: 2,
        name: 'Change Requested'
      },
      status: 2
    });
    const problemModel = await this.store.findRecord('problem', problem.id, {include: 'requester,stats'});
    await renderComponent({
      model: problemModel,
      currentEntity: problemModel.toJSON(),
    });
    assert.ok(SummaryComponent.slaPausedBadgeExists, 'SLA Paused is shown');
    assert.ok(SummaryComponent.slaPausedTimeExists, 'SLA Paused time is shown');
  });

  test('Should not show SLA Paused if the problem status sla timer is on', async function (assert) {
    stubCurrentAccount({isProblemSlaPolicyEnabled: true});

    const problem = this.server.create('problem', 'withRequester', 'withStats', {
      summary_status: {
        id: 1,
        name: 'Open'
      },
      status: 1
    });
    const problemModel = await this.store.findRecord('problem', problem.id, {include: 'requester,stats'});
    await renderComponent({
      model: problemModel,
      currentEntity: problemModel.toJSON(),
    });
    assert.notOk(SummaryComponent.slaPausedBadgeExists, 'SLA Paused is not shown');
    assert.notOk(SummaryComponent.slaPausedTimeExists, 'SLA Paused time is not shown');
  });

  test('should not show due by edit icon when the user has not edit privilege', async function (assert) {
    stubCurrentAccount({isProblemSlaPolicyEnabled: true});
    const problem = this.server.create('problem', 'withRequester', 'withStats');
    const problemModel = await this.store.findRecord('problem', problem.id, {include: 'requester,stats'})

    await renderComponent({
      model: problemModel,
      currentEntity: problemModel.toJSON(),
      canEditProblem: false
    });

    assert.notOk(SummaryComponent.editDueByBtnExists, 'Edit Due by is not shown');
  });
});
