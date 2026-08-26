import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';

import alertsTab from 'freshservice/tests/pages/components/module-tickets/tabs/alert';
import sinon from "sinon";

module('Integration | Component | module-tickets | details | tabs | alerts | list', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  const canManageAlerts = sinon.stub().returns(true);
  const detachAlertConfirmation = sinon.spy();
  const showFreddyIcon = sinon.stub().returns(true);


  async function renderComponent(alerts_cnt) {

    this.server.createList('alert', alerts_cnt);
    const alertsList = await this.store.findAll('alert')

    this.setProperties({ alertsList });
    await render(hbs`
        <ModuleTickets::Details::Tabs::Alerts::List
            @alertsList 							= {{this.alertsList}}
            @canManageAlerts			    = {{this.canManageAlerts}}
            @detachAlertConfirmation 	= {{this.detachAlertConfirmation}}
            @showFreddyIcon 					= {{this.showFreddyIcon}}
            @viewMoreText							= "fs.tickets.alerts.view_all_alerts"
            @viewLessText							= "fs.tickets.alerts.view_less_alerts"
            @enableViewMoreAfter			= "394.1"/>`);
  }

  hooks.beforeEach(async function () {

    this.store = this.owner.lookup('service:store');


    this.setProperties({
      canManageAlerts,
      detachAlertConfirmation,
      showFreddyIcon
    })
  })

  test('it should render list without view more button if alerts are less than 5', async function (assert) {
    const ALERTS_CNT = 4;

    await renderComponent.call(this, ALERTS_CNT);
    assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT, 'Alerts are rendered as expected');
    assert.notOk(alertsTab.viewMoreBtn.isPresent, 'View more text button should not render');
  });

  test('it should render list with view more button if alerts are more than 5', async function (assert) {
    const ALERTS_CNT = 15;

    await renderComponent.call(this, ALERTS_CNT);
    assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT, 'Alerts are rendered as expected');
    assert.equal(alertsTab.viewMoreBtn.text, this.intl.t('fs.tickets.alerts.view_all_alerts'), 'View more text button should  rendered');

    await alertsTab.viewMoreBtn.click();

    assert.equal(alertsTab.alertsListContainer.alertList.length, ALERTS_CNT, 'Alerts are rendered as expected');
    assert.equal(alertsTab.viewMoreBtn.text, this.intl.t('fs.tickets.alerts.view_less_alerts'), 'View Less text button should rendered');

  });

  test('detach confirmation should be called when click on detach alert button',async function(assert){
    const ALERTS_CNT = 1;

    await renderComponent.call(this, ALERTS_CNT);
		assert.notOk(alertsTab.alertsListContainer.alertList.objectAt(0).isDetachDisabled, 'Archived alert detach button is enabled as expected');

    await alertsTab.alertsListContainer.alertList.objectAt(0).detachAlert();
    assert.ok(detachAlertConfirmation.calledOnce,"Detach confirmation was called");
  })



}
);
