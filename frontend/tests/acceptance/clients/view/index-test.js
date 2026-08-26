import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { visit, currentURL, triggerEvent } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import ClientListPage from 'freshservice/tests/pages/components/module-clients/list';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

module('Acceptance | Clients | View | index ', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	const testAccount = {
		currentWorkspaceId: 1,
		preferences: { shortcuts_enabled: false }
	};
	hooks.beforeEach(function () {
		stubCurrentAccount(testAccount);
		stubCurrentUser({
			privileges: ['view_workspace', 'manage_workspace'],
		});
		this.currentAccount = this.owner.lookup('service:current-account');
	});
	test('MSP_ENV: redirects to dashboard if msp is false', async function (assert) {
		stubCurrentUser({
			privileges: ['']
		});
		await visit('/clients/view');

		assert.strictEqual(
			currentURL(),
			'/dashboard/default',
			'User is redirected to the dashboard when msp is false'
		);
	});

	test('MSP_ENV: redirects to default view route when msp is true', async function (assert) {
		stubCurrentAccount({...testAccount, msp: true});
		stubCurrentUser({
				privileges: ['view_workspace']
			});
		this.currentAccount = this.owner.lookup('service:current-account');
		await visit('/clients/view');
	   
		const defaultViewRoute = '/clients/view/all?order_by=created_at&order_type=desc';
		
		assert.equal(
		  currentURL(),
		  defaultViewRoute,
		  'User is redirected to the default view route when msp is true'
		);
	});

	test('MSP_ENV: it shows import menu and opens import modal when clicked and can cancel in intermediate step', async function (assert) {
		stubCurrentAccount({
			...testAccount,
			msp: true,
		});
		await visit('/clients/view/all');

		assert.false(
			ClientListPage.importModal.isModalPresent,
			'Import modal is not visible'
		);

		await ClientListPage.clickImportMenu();
		await ClientListPage.importMenuItems.objectAt(0).clickItem();

		assert.true(
			ClientListPage.importModal.isModalPresent,
			'Import modal is visible'
		);
		assert.equal(
			ClientListPage.importModal.title,
			this.intl.t('fs.clients.list.import.titles.client_import'),
			'Import modal title is correct'
		);

		await triggerEvent('[name="files[]"]', 'change', {
			files: [
				new File(
					['name,age\n'.concat(Array(11).join('John Doe,30\n'))],
					'sample-csv-file.csv',
					{ type: 'text/csv' }
				),
			],
		});

		await ClientListPage.importModal.clickNext();

		// click cancel to close
		await ClientListPage.importModal.clickCancel();
		assert.false(
			ClientListPage.importModal.isModalPresent,
			'Import modal is closed'
		);
	});
});
