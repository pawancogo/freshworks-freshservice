import { skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import moment from 'moment';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import statusIncident from 'freshservice/tests/pages/components/app-components/status-page/incident';

skip('Integration | Component | app-components/status-page/incident', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  const TEST_ACCOUNT = {
    features: ["status_page"]
  };

  const TEST_USER = {
    privileges: ["manage_status_page_incidents"]
  };

  const STATUS = {
    1: 'ongoing',
    2: 'resolved'
  };

  hooks.beforeEach(async function () {
    stubCurrentAccount(TEST_ACCOUNT);
    stubCurrentUser(TEST_USER)
    this.store = this.owner.lookup('service:store');
    this.server.createList("status-page", 1);
		const model = await this.store.findAll('status-page');
		const statusPageObject = model.firstObject;
    const ticket = this.server.create('ticket', { type: 'Incident', status: 1, source: 2, priority: 2 }, 'withStatusPageRef');
    setProperties(this, {
      model: ticket,
      statusPageModel: {
        statusPage: statusPageObject
      }
    });
});

  test('it renders status page incident', async function(assert) {
 
    await render(hbs`<AppComponents::StatusPage::Incident @source={{this.model}} @additionalInfo={{this.statusPageModel}}/>`);
    const statusPageIncident = await this.store.peekRecord('status-incident', this.model.statusPageRefId, {
      adapterOptions: {
        page_id: this.statusPageModel.statusPage.id
      }
    });

    const displayText = statusPageIncident.createdAt === statusPageIncident.updatedAt ? 'published_on' : 'updated_on'
    const displayTime = moment(statusPageIncident.updatedAt).format('MMM D, YYYY [at] h:mm A');

    assert.ok(statusIncident.statusPageContainer.isVisible, 'Status Page container is visible');
    assert.equal(statusIncident.humanDisplayId.text, statusPageIncident.humanDisplayId);
    assert.equal(statusIncident.status.text, this.intl.t(`fs.common.${STATUS[statusPageIncident.status]}`));
    assert.equal(statusIncident.title.text, statusPageIncident.title);
    assert.equal(statusIncident.detailsText.text, this.intl.t(`fs.common.${displayText}`));
    assert.equal(statusIncident.detailsTime.text, displayTime);
  });

  test('it should show Add status page incident button for a ticket without status incident', async function(assert) {
    const ticket = this.server.create('ticket');
    setProperties(this, {
      model: ticket
    });
    await render(hbs`<AppComponents::StatusPage::Incident @source={{this.model}} @additionalInfo={{this.statusPageModel}}/>`);
    assert.equal(statusIncident.publishIncidentBtn.text, this.intl.t('fs.status_page.tickets.widget.publish_incident'));
  });

  test('Should show post/update button', async function(assert) {
    const statusPageIncident = await this.store.peekRecord('status-incident', this.model.statusPageRefId, {
      adapterOptions: {
        page_id: this.statusPageModel.statusPage.id
      }
    });

    if (statusPageIncident) {
      statusPageIncident.set('isResolved', false);
    }
 
    await render(hbs`<AppComponents::StatusPage::Incident @source={{this.model}} @additionalInfo={{this.statusPageModel}}/>`);
    assert.equal(statusIncident.postUpdateBtn.text, this.intl.t('fs.status_page.tickets.widget.post_update'));
  });
});