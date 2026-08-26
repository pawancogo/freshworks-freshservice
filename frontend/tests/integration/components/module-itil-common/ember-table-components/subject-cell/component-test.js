import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, triggerEvent } from '@ember/test-helpers';
import { setProperties } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

import TableCells from 'freshservice/tests/pages/components/ui-components/ember-table-wrapper/column-cells';

module('Integration | Component | module-itil-common/ember-table-components/subject-cell', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('tickets');
    this.server.loadFixtures('requesters');
  });

  test('Should render subject cell with ticket description', async function(assert) {
    stubCurrentUser({ isAdmin: true, preferences: { ticket_ui_preference: 'table' } });

    let ticket = await this.store.findRecord('ticket', 12);
    setProperties(this, {
      ignoreFooter: true,
      moduleLocation: false,
      row: ticket,
      options: { module: 'ticket' },
      value: ticket.subject
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::SubjectCell @ignoreFooter={{this.ignoreFooter}} @moduleLocation={{this.moduleLocation}} @row={{this.row}} @value={{this.value}} @options={{this.options}} />`);

    assert.ok(TableCells.subjectCard.exists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');
    assert.ok(TableCells.subjectCard.contentExists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseleave');
  });

  test('Should render subject cell with description and no footer', async function(assert) {
    stubCurrentUser({ isAdmin: true, preferences: { problem_ui_preference: 'table' } });

    this.server.loadFixtures('problems');
    let problem = await this.store.findRecord('problem', 1);
    setProperties(this, {
      ignoreFooter: true,
      moduleLocation: false,
      row: problem,
      options: { module: 'problem' },
      value: problem.subject
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::SubjectCell @ignoreFooter={{this.ignoreFooter}} @moduleLocation={{this.moduleLocation}} @row={{this.row}} @value={{this.value}} @options={{this.options}} />`);

    assert.ok(TableCells.subjectCard.exists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');
    assert.notOk(TableCells.subjectCard.footerExists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseleave');
  });

  test('Should render subject cell with conversation data', async function(assert) {
    stubCurrentUser({ isAdmin: true, preferences: { ticket_ui_preference: 'table' } });

    let ticket = await this.store.findRecord('ticket', 27);
    setProperties(this, {
      ignoreFooter: true,
      moduleLocation: false,
      row: ticket,
      options: { module: 'ticket' },
      value: ticket.subject
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::SubjectCell @ignoreFooter={{this.ignoreFooter}} @moduleLocation={{this.moduleLocation}} @row={{this.row}} @value={{this.value}} @options={{this.options}} />`);

    assert.ok(TableCells.subjectCard.exists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');
    assert.ok(TableCells.subjectCard.contentExists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseleave');
  });

  test('Should render email delivery failed icon and banner in subject cell on email delivery failed', async function(assert) {
    stubCurrentUser({ isAdmin: true, preferences: { ticket_ui_preference: 'table' } });

    let ticket = await this.store.findRecord('ticket', 375);
    ticket.emailFailure = true;

    setProperties(this, {
      ignoreFooter: true,
      moduleLocation: false,
      row: ticket,
      options: { module: 'ticket' },
      value: ticket.subject
    });

    await render(hbs`<ModuleItilCommon::EmberTableComponents::SubjectCell @ignoreFooter={{this.ignoreFooter}} @moduleLocation={{this.moduleLocation}} @row={{this.row}} @value={{this.value}} @options={{this.options}} />`);
    assert.ok(TableCells.subjectCard.exists);
    assert.ok(TableCells.subjectCard.emailDeliveryFailedIconExists);
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseenter');
    assert.ok(TableCells.subjectCard.contentExists);
    assert.ok(TableCells.subjectCard.emailDeliveryFailedBannerExists);
    assert.equal(TableCells.subjectCard.emailDeliveryFailedBannerText, this.intl.t("fs.common.email_delivery_status"));
    await triggerEvent('[data-test-id="subject-card-wrapper"]', 'mouseleave');
  });
});
