import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setProperties } from '@ember/object';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import detailsHeader from 'freshservice/tests/pages/components/app-components/status-page/incident/details/header';

module('Integration | Component | app-components/status-page/incident/details/header', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  let sinon;

  hooks.beforeEach(async function () {
    sinon = getSinonContext();
    this.store = this.owner.lookup('service:store');
    this.server.createList("status-page", 1);
    const model = await this.store.findAll('status-page');
    const statusPageObject = model.firstObject;
    const ticket = this.server.create('ticket',{
      type: 'Incident',
      status: 1,
      source: 2,
      priority: 2
    }, 'withStatusPageRef');
    const statusPageIncident = await this.store.findRecord('status-incident', ticket.statusPageRefId, {
      adapterOptions: {
        page_id: statusPageObject.id
      }
    });
    setProperties(this, {
      statusPageIncidentModel: statusPageIncident,
      statusPage: statusPageObject,
      showResolveConfirmation: sinon.spy(),
      showDeleteConfirmation: sinon.spy(),
      isStatusResolved: sinon.spy(),
      showEditForm: sinon.spy()
    });
  });

  test('it renders details header section', async function(assert) {

    await render(hbs`<AppComponents::StatusPage::Incident::Details::Header
    @statusPage={{this.statusPage}}
    @statusIncident={{this.statusPageIncidentModel}}
    @onResolve={{this.showResolveConfirmation}}
    @onDelete={{this.showDeleteConfirmation}}
    @hasUpsertPermission={{true}}
    @hasDeletePermission={{true}}
    @onEdit={{this.showEditForm}} />`);
    const displayId = `${this.statusPageIncidentModel.humanDisplayId} | ${this.statusPage.name}`
    assert.ok(detailsHeader.headerSection, 'Incident Details header section is displayed');
    assert.equal(detailsHeader.humanDisplayId.text, displayId, 'Human display id is displayed');
    assert.equal(detailsHeader.viewStatusPageLink, `${this.statusPage.publicURL}/incidents/${this.statusPageIncidentModel.id}`);
    assert.equal(detailsHeader.viewOnStatusPage.text, this.intl.t('fs.status_page.incident.view_on_status_page'));
    await detailsHeader.moreButton.click();
    assert.equal(detailsHeader.editButton.text, this.intl.t('fs.common.edit'));
    assert.equal(detailsHeader.deleteButton.text, this.intl.t('fs.common.delete'));
    assert.ok(detailsHeader.deleteButton.isPresent, 'Delete button is present when hasDeletePermission is true');
  });

  test('Should show resolve button', async function(assert) {
   this.set('statusPageIncidentModel', { isResolved: false });
    await render(hbs`<AppComponents::StatusPage::Incident::Details::Header
    @statusPage={{this.statusPage}}
    @statusIncident={{this.statusPageIncidentModel}}
    @onResolve={{this.showResolveConfirmation}}
    @onDelete={{this.showDeleteConfirmation}}
    @hasUpsertPermission={{true}}
    @hasDeletePermission={{false}}
    @onEdit={{this.showEditForm}} />`);
    assert.equal(detailsHeader.resolveButton.text, this.intl.t('fs.common.resolve'));
    assert.notOk(detailsHeader.deleteButton.isPresent, 'Delete button is not present when hasDeletePermission is false');
  });
});