import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setProperties } from '@ember/object';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import detailsHeader from 'freshservice/tests/pages/components/app-components/status-page/maintenance/details/header';
import { MAINTENANCE_STATUSES_ID_DETAILS_MAP } from 'freshservice/constants/app-components/status-page';

module('Integration | Component | app-components/status-page/maintenance/details/header', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  let sinon;

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    sinon = getSinonContext();
    this.server.createList("status-page", 1);
    // creating user with id = 1(static)
    this.server.create("user", {id: 1});
		const model = await this.store.findAll('status-page');
	  const statusPage = model.firstObject;
    const maintenanceWindow = this.server.create('maintenance-window', {}, 'withStatusPageRef');
    const statusPageMaintenance = await this.store.findRecord('status-maintenance', maintenanceWindow.statusPageRefId, {
      adapterOptions: {
        page_id: statusPage.id,
				channel_name: 'maintenance-windows',
				channel_id: maintenanceWindow.id
      }
    });
    setProperties(this, {
      statusPageMaintenanceModel: statusPageMaintenance,
      statusPage: statusPage,
      onDelete: sinon.spy(),
      onEdit: sinon.spy()
    });
  });

  test('it renders details header section', async function(assert) {
    await render(hbs`<AppComponents::StatusPage::Maintenance::Details::Header
      @statusPage={{this.statusPage}}
      @statusMaintenance={{this.statusPageMaintenanceModel}}
      @onDelete={{this.onDelete}}
      @onEdit = {{this.onEdit}}
      @hasUpsertPermission = {{true}}
      @hasDeletePermission= {{true}}
    />`);
    const displayId = `${this.statusPageMaintenanceModel.humanDisplayId} | ${this.statusPage.name}`
    assert.ok(detailsHeader.headerSection, 'Maintenance Details header section is displayed');
    assert.equal(detailsHeader.humanDisplayId, displayId, 'Human display id is displayed');
    assert.equal(detailsHeader.status, this.intl.t(MAINTENANCE_STATUSES_ID_DETAILS_MAP[this.statusPageMaintenanceModel.status].labelKey), "Status is displayed");
    assert.equal(detailsHeader.viewStatusPageLinkUrl, `${this.statusPage.publicURL}/incidents/${this.statusPageMaintenanceModel.id}`, 'View status page link is displayed');
    await detailsHeader.clickMoreButton();
    assert.ok(detailsHeader.editButtonVisible, 'Edit button is displayed after clicking more button');
    assert.ok(detailsHeader.deleteButtonVisible, 'Delete button is displayed after clicking more button');
  });

  test('it calls onDelete hook when delete button is clicked', async function(assert) {
    await render(hbs`<AppComponents::StatusPage::Maintenance::Details::Header
      @statusPage={{this.statusPage}}
      @statusMaintenance={{this.statusPageMaintenanceModel}}
      @onDelete={{this.onDelete}}
      @onEdit = {{this.onEdit}}
      @hasUpsertPermission = {{true}}
      @hasDeletePermission= {{true}}
    />`);
    await detailsHeader.clickMoreButton();
    await detailsHeader.clickDeleteButton();
    assert.ok(this.onDelete.called);
  });

  test('it calls onEdit hook when edit button is clicked', async function(assert) {
    await render(hbs`<AppComponents::StatusPage::Maintenance::Details::Header
      @statusPage={{this.statusPage}}
      @statusMaintenance={{this.statusPageMaintenanceModel}}
      @onDelete={{this.onDelete}}
      @onEdit = {{this.onEdit}}
      @hasUpsertPermission = {{true}}
    />`);
    await detailsHeader.clickMoreButton();
    await detailsHeader.clickEditButton();
    assert.ok(this.onEdit.called);
  });
});
