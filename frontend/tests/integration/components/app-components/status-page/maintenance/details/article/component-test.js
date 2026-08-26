import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import moment from 'moment';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setProperties } from '@ember/object';
import detailsArticle from 'freshservice/tests/pages/components/app-components/status-page/maintenance/details/article';

module('Integration | Component | app-components/status-page/maintenance/details/article', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');

    this.server.createList("status-page", 1);
    // creating user with id = 1(static)
    this.server.create("user", {id: 1});
		const model = await this.store.findAll('status-page');
		const statusPageObject = model.firstObject;
    const maintenanceWindow = this.server.create('maintenance-window', {}, 'withStatusPageRef');
    const statusPageMaintenance = await this.store.findRecord('status-maintenance', maintenanceWindow.statusPageRefId, {
      adapterOptions: {
        page_id: statusPageObject.id,
				channel_name: 'maintenance-windows',
				channel_id: maintenanceWindow.id
      }
    });
    setProperties(this, {
      statusPageMaintenanceModel: statusPageMaintenance
    });
  });

  test('it renders details article section', async function(assert) {
    await render(hbs`<AppComponents::StatusPage::Maintenance::Details::Article @statusMaintenance={{this.statusPageMaintenanceModel}}/>`);
    const createdTime = moment(this.statusPageMaintenanceModel.createdAt).format('MMM D, h:mm A');

    assert.equal(detailsArticle.maintenanceTitle, this.statusPageMaintenanceModel.title, "Maintenance title is displayed");
    assert.ok(detailsArticle.createdOn, "Created on label is displayed");
    assert.equal(detailsArticle.createdTime, createdTime, "Created time is formatted displayed");
    assert.ok(detailsArticle.createdBy, "Published by label is displayed");
    assert.equal(detailsArticle.agentName, this.statusPageMaintenanceModel.user.get('name'), "Agent name is displayed");
    assert.equal(detailsArticle.agentEmail, `(${this.statusPageMaintenanceModel.user.get('email')})`, "Agent email is displayed within parantheses");
    assert.equal(detailsArticle.descriptionBody, this.statusPageMaintenanceModel.description, "Description is displayed before view more toggle is clicked");
    await detailsArticle.clickViewMoreToggle();
    assert.equal(detailsArticle.descriptionBody, this.statusPageMaintenanceModel.description, "Description is displayed after view more toggle is clicked");
  });
});
