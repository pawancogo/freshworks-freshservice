import { module, test } from 'qunit';
import { visit, currentURL } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupWindowMock } from 'ember-window-mock';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import CLIENT from 'freshservice/mirage/fixtures/clients/client';
import Response from "ember-cli-mirage/response";
import Export from 'freshservice/tests/pages/components/module-clients/export';
import ClientListPage from 'freshservice/tests/pages/components/module-clients/list';

const TEST_ACCOUNT = {
	temp_features: [],
	msp: true,
};

const FAILED_USER_NAME = 'Test user';

module('Acceptance | module-clients/client-list', function (hooks) {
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
		this.server.post('/api/_/workspaces', (schema, request) => {
			const parsedBody = JSON.parse(request.requestBody);
			if (parsedBody.workspace.name === FAILED_USER_NAME) {
				return new Response(
					409,
					{},
					{
						description: 'Validation failed',
						errors: [
							{
								field: 'name',
								message: 'Duplicate name message',
								code: 'duplicate_value',
							},
						],
					}
				);
			}
			const response = schema.create('workspace', {});
			const workspace = parsedBody.workspace;
			workspace.id = response.id;
			workspace.metadata.location.id = response.id;
			return workspace;
		});
		// @aravindhs detail page
		this.server.get('/api/_/workspaces/:id', () => {
			return {
				workspace: CLIENT
			}
		});
	});

	test('visiting clients list index page without msp access redirects them to dashboard with warning', async function (assert) {
		stubCurrentUser({
			privileges: ['']
		});
		const dangerToasterSpy = spyFlashMessage('danger');
		await visit('/clients');
		assert.ok(
			dangerToasterSpy.calledWith(
				this.intl.t('fs.errors.not_allowed')
			),
			'warning message is displayed'
		);
		assert.equal(
			currentURL(),
			'/dashboard/default',
			'user is redirected to dashboard'
		);
	});

	test('visiting client list page without msp access redirects them to dashboard with warning', async function (assert) {
		stubCurrentUser({
			privileges: ['']
		});
		const dangerToasterSpy = spyFlashMessage('danger');
		await visit('/clients/view');
		assert.ok(
			dangerToasterSpy.calledWith(
				this.intl.t('fs.errors.not_allowed')
			),
			'warning message is displayed'
		);
		assert.equal(
			currentURL(),
			'/dashboard/default',
			'user is redirected to dashboard'
		);
	});

	test('MSP_ENV: visiting client list page with export modal params (true and type) shows export modal', async function (assert) {
		stubCurrentUser({
			privileges: ['view_workspace', 'manage_workspace', 'manage_locations', 'view_locations']
		});

		await visit('/clients/view?showExportModal=true&exportModalType=location');

		assert.ok(Export.isVisible, 'Export page is visible');
		assert.notOk(Export.exportNotification.isPresent, 'Export notification is not present on export page');
		await Export.closeExportModal();
		assert.notOk(Export.isVisible, 'Export modal is closed');
		const url = new URL(currentURL(), window.location.origin);
		const queryParams = Object.fromEntries(url.searchParams.entries());
		// on close of export modal, query params should be removed
		assert.notOk(Object.prototype.hasOwnProperty.call(queryParams, 'showExportModal'), 'showExportModal is removed from query params');
		assert.notOk(Object.prototype.hasOwnProperty.call(queryParams, 'exportModalType'), 'exportModalType is removed from query params');
		// on open of export modal, query params should be added
		await ClientListPage.clickExportMenu();
		await ClientListPage.exportMenuItems.objectAt(1).clickItem();
		assert.ok(Export.isVisible, 'Export page is visible after clicking export menu');
		const newUrl = new URL(currentURL(), window.location.origin);
		const newQueryParams = Object.fromEntries(newUrl.searchParams.entries());
		assert.ok(Object.prototype.hasOwnProperty.call(newQueryParams, 'showExportModal'), 'showExportModal is present in query params');
		assert.ok(Object.prototype.hasOwnProperty.call(newQueryParams, 'exportModalType'), 'exportModalType is present in query params');
	});
});
