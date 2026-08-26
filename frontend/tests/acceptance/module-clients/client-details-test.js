import { module, test } from 'qunit';
import { visit, currentURL } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupWindowMock } from 'ember-window-mock';
import CLIENT from 'freshservice/mirage/fixtures/clients/client';
import Details from 'freshservice/tests/pages/components/module-clients/details';
import DetailsLocation from 'freshservice/tests/pages/components/module-clients/details/locations';
import Export from 'freshservice/tests/pages/components/module-clients/export';

const TEST_ACCOUNT = {
	temp_features: [],
	msp: true,
};


module('MSP_ENV: Acceptance | module-clients/client-details', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser({
			privileges: ['view_workspace']
		});
	
		this.server.get('/api/_/workspaces/:id', () => {
			return {
				workspace: CLIENT
			}
		});
	});

    test('Client details are displayed', async function (assert) {
        await visit('/clients/1');

        await assert.equal(currentURL(), '/clients/1?current_tab=details', 'Client details page is displayed');
        await assert.ok(Details.clientDescriptionExists, 'Client description is present');
        await assert.ok(Details.locationCard.isPresent, 'Client location card is present');
        await assert.equal(Details.locationCard.primaryLocationName, CLIENT.metadata.location.name, 'Client location card title is correct');
        await assert.ok(Details.contactCard.isPresent, 'Client contacts card is present');
        await assert.equal(Details.contactCard.primaryContactName, CLIENT.metadata.primary_contact.first_name + ' ' + CLIENT.metadata.primary_contact.last_name, 'Client contacts card title is correct');
        await assert.ok(Details.supportPortalCard, 'Client support portal card is present');
        await assert.ok(Details.domainCard, 'Client email domain card is present');
        await assert.ok(Details.additionalInfoCard, 'Client additional info card is present');
        await assert.equal(Details.additionalInfoCard.container.items.length, 8, 'Client additional info card container has correct number of items');
        await assert.equal(Details.additionalInfoCard.container.items[0].title, 'Test check', 'Client additional info card left container first item title is correct');
        await assert.equal(Details.additionalInfoCard.container.items[0].value, 't:fs.common.no:()', 'Client additional info card left container first item value is correct');
        await assert.equal(Details.additionalInfoCard.container.items[2].title, 'Date custom', 'Client additional info card right container second item title is correct');
        await assert.equal(Details.additionalInfoCard.container.items[2].value, '02 Dec, 2024', 'Client additional info card right container second item value is correct');
    });

	test('MSP_ENV: Verify local export functionality and global export navigation with export modal visibility', async function (assert) {
		stubCurrentUser({
			privileges: [
				'view_workspace',
				'view_locations',
				'manage_locations',
				'view_contacts',
				'manage_contacts',
				'view_departments',
				'manage_department',
			],
		});
		await visit('/clients/3');
		await Details.detailPageTabs[1].click();

		assert.ok(DetailsLocation.isPresent, 'Locations tab is present');
		await DetailsLocation.clickExportBtn();
		assert.ok(Export.exportNotification.isPresent, 'Export notification is present');
		await Export.closeExportModal();
		assert.notOk(Export.exportNotification.isPresent, 'Export notification is closed');

		// reopen
		await DetailsLocation.clickExportBtn();
		assert.ok(Export.exportNotification.isPresent, 'Export notification is present again');

		const message = `${this.intl.t('fs.clients.list.export.step1_export_info', {
			client: 'test82',
			modules: this.intl.t('fs.modules.locations')
		})} ${this.intl.t('fs.clients.list.export.export_path')} ${this.intl.t('fs.common.export')}`;
		assert.equal(Export.exportNotification.message, message, 'Export notification message is shown');

		await Export.exportNotification.click();
	
		const url = new URL(currentURL(), window.location.origin);
		const queryParams = Object.fromEntries(url.searchParams.entries());

		assert.equal(queryParams.showExportModal, 'true', 'showExportModal is correct');
		assert.equal(queryParams.exportModalType, 'location', 'exportModalType is correct');

		assert.ok(Export.isVisible, 'Export page is visible');
		assert.notOk(Export.exportNotification.isPresent, 'Export notification is not present on export page');
	});

	test('MSP_ENV: Able to open import modal from client locations tab', async function (assert) {
		stubCurrentUser({
			privileges: ['view_workspace', 'manage_workspace', 'manage_locations', 'view_locations'],
		});
		await visit('/clients/3');
		await Details.detailPageTabs[1].click();

		assert.notOk(DetailsLocation.importModal.isModalPresent, 'Import modal is not visible initially');
		await DetailsLocation.clickImportBtn();
		assert.ok(
			DetailsLocation.importModal.isModalPresent,
			'Import modal is visible after clicking import button'
		)
		assert.equal(
			DetailsLocation.importModal.title,
			this.intl.t('fs.clients.list.import.titles.location_import'),
			'Import modal title is correct'
		);

		// close modal
		await DetailsLocation.importModal.clickCancel();
		assert.notOk(DetailsLocation.importModal.isModalPresent, 'Import modal is closed after clicking cancel')
	});
});
