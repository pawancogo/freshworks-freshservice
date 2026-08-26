import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import moment from 'moment';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setProperties } from '@ember/object';
import detailsArticle from 'freshservice/tests/pages/components/app-components/status-page/incident/details/article';

module('Integration | Component | app-components/status-page/incident/details/article', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  const STATUS = {
    1: 'ongoing',
    2: 'resolved'
  };

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    
    this.server.createList("status-page", 1);
		const model = await this.store.findAll('status-page');
		const statusPageObject = model.firstObject;
    const ticket = this.server.create('ticket', { type: 'Incident', status: 1, source: 2, priority: 2 }, 'withStatusPageRef');
    const statusPageIncident = await this.store.findRecord('status-incident', ticket.statusPageRefId, {
      adapterOptions: {
        page_id: statusPageObject.id
      }
    });
    setProperties(this, {
      statusPageIncidentModel: statusPageIncident,
      statusPageModel: {
        statusPage: statusPageObject
      }
    });
  });

  test('it renders details article section', async function(assert) {

    await render(hbs`<AppComponents::StatusPage::Incident::Details::Article @statusIncident={{this.statusPageIncidentModel}}/>`);
    const agentsGroup = await this.statusPageIncidentModel.user;
    const displayTime = moment(this.statusPageIncidentModel.startedAt).format('MMM D, h:mm A');
    const emailWithParentheses = detailsArticle.agentEmail.text;
    const emailWithoutParentheses = emailWithParentheses.replace(/[()]/g, '');

    assert.equal(detailsArticle.incidentTitle.text, this.statusPageIncidentModel.title);
    assert.equal(detailsArticle.status.text, this.intl.t(`fs.common.${STATUS[this.statusPageIncidentModel.status]}`));
    assert.equal(detailsArticle.startedOn.text, ''.concat(this.intl.t('fs.common.started_on'), ':'));
    assert.equal(detailsArticle.incidentStartedTime.text, displayTime);
    assert.equal(detailsArticle.createdBy.text, ''.concat(this.intl.t('fs.common.created_by'), ':'));
    assert.equal(detailsArticle.agentName.text, agentsGroup.name);
    assert.equal(emailWithoutParentheses, agentsGroup.email);
    assert.equal(detailsArticle.viewMoreDescription.text, this.statusPageIncidentModel.description);
    await detailsArticle.viewMoreToggle.click();
    assert.equal(detailsArticle.viewMoreDescription.text, this.statusPageIncidentModel.description);
  });
});
