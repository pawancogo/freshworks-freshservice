import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupWindowMock } from 'ember-window-mock';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render, settled, click, focus, fillIn, blur } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import Service from '@ember/service';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import storageConfiguration from 'freshservice/tests/pages/components/admin/document-templates/storage-configuration';

class MockMarketplaceAdapterService extends Service {
	initializeMarketplaceManager() {
		return { getApps: () => {} };
	}
}

module('Integration | Component | admin/document-templates/storage-configuration', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function() {
		stubRouter();
		stubCurrentAccount();

		set(this, 'store', this.owner.lookup('service:store'));
		this.intl = this.owner.lookup('service:intl');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		set(this, 'sinon', getSinonContext());

		this.modelSchema = this.store.createRecord('document-template', { storageAppId: 697728, state: 'active' });

		// app gallery init mock
		this.owner.unregister('service:marketplaceAdapter');
		MockMarketplaceAdapterService.self = this;
		this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);

		set(this, 'onAppSelect', () => {});
		set(this, 'tabSelect', () => {});
		set(this, 'validator', () => {});
	});

	async function renderComponent() {
		await render(hbs`
			<Admin::DocumentTemplates::StorageConfiguration
				@tabList               = {{this.tabs}}
				@modelSchema           = {{this.modelSchema}}
				@currentTab            = {{this.currentTab}}
				@tabSelect             = {{this.tabSelect}}
				@isLoadingFrame        = {{this.isLoadingFrame}}
				@onAppSelect           = {{this.onAppSelect}}
				@placeholdersConfig    = {{this.placeholdersConfig}}
				@allPlaceholders       = {{this.allPlaceholders}}
				@validator             = {{this.validator}}
				@errorMessage          = {{this.errorMessage}}
			/>
		`);
	}

	test('No apps installed', async function(assert) {
		assert.expect(1);
		this.server.storageAppsNotInstalled = true;
		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();
		assert.ok(storageConfiguration.isAppsListVisible, 'Displays uninstalled apps');
		this.server.storageAppsNotInstalled = false;
	});

	test('Storage apps api failure', async function(assert) {
		assert.expect(1);
		this.server.isStorageAppsApiFailure = true;

		let errorToastrSpy = spyFlashMessage("danger");
		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();
		assert.ok(errorToastrSpy.calledOnce, 'Error toastr is displayed once for storage apps api failure');
		this.server.isStorageAppsApiFailure = false;
	});

	test('Disabled storage app shows warning alert', async function(assert) {
		assert.expect(1);
		this.server.disableStorageApp = true;

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.isStorageAppWarningAlertVisible, 'Warning alert is shown when selected storage app is disabled');
		this.server.disableStorageApp = false;
	});

	test('[test-id: 61821503] After disable: Configure Storage retains storage URL and shows disabled warning', async function(assert) {
		assert.expect(5);
		this.server.disableStorageApp = true;
		const retainedPath = 'sites/HR/Documents/{{ticket.id}}';
		this.modelSchema = this.store.createRecord('document-template', {
			storageAppId: 697728,
			state: 'active',
			storageConfig: { storage_path: retainedPath }
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.isStorageAppWarningAlertVisible, 'Disabled-app warning alert is shown on template Configure Storage');
		assert.ok(storageConfiguration.storagePathTextarea.isVisible, 'Storage path block remains visible with a configured path');
		assert.ok(
			storageConfiguration.storagePathTextarea.prefixText.includes('yourdomain.sharepoint.com'),
			'SharePoint site URL prefix is still shown'
		);
		assert.strictEqual(
			storageConfiguration.storagePathTextarea.textareaValue,
			retainedPath,
			'Previously saved storage path segment is retained in the textarea'
		);
		const textareaEl = document.querySelector('#placeholder-textarea');
		assert.ok(textareaEl?.disabled, 'Storage path field is disabled while the storage app is disabled');

		this.server.disableStorageApp = false;
	});

	test('Clicking install button opens marketplace modal', async function(assert) {
		assert.expect(3);
		this.server.storageAppsNotInstalled = true;

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.isInstallSharepointButtonPresent, 'Install button is present');
		await storageConfiguration.installSharepointButton();

		assert.ok(storageConfiguration.isStorageAppModalVisible, 'Marketplace modal is opened');
		assert.ok(storageConfiguration.isMarketplaceContentVisible, 'Marketplace content container is visible');
		this.server.storageAppsNotInstalled = false;
	});

	test('App install flow closes modal and refreshes apps list', async function(assert) {
		assert.expect(4);
		this.server.storageAppsNotInstalled = true;

		let appEventCallback;
		const onAppSelectSpy = this.sinon.spy((app, callback) => { appEventCallback = callback; });
		set(this, 'onAppSelect', onAppSelectSpy);

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.isAppsListVisible, 'Uninstalled apps are shown');
		await storageConfiguration.installSharepointButton();
		assert.ok(storageConfiguration.isStorageAppModalVisible, 'Marketplace modal is opened');

		this.server.storageAppsNotInstalled = false;
		if (appEventCallback) { appEventCallback(); }
		await settled();

		assert.notOk(storageConfiguration.isStorageAppModalVisible, 'Marketplace modal is closed after installation');
		assert.ok(storageConfiguration.isStorageAppSelectDropdownVisible, 'Storage app select dropdown is visible after installation');
	});

	test('App install flow shows newly installed app in dropdown', async function(assert) {
		assert.expect(3);
		this.server.storageAppsNotInstalled = true;

		let appEventCallback;
		const onAppSelectSpy = this.sinon.spy((app, callback) => { appEventCallback = callback; });
		set(this, 'onAppSelect', onAppSelectSpy);

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		await storageConfiguration.installSharepointButton();

		this.server.storageAppsNotInstalled = false;
		if (appEventCallback) { appEventCallback(); }
		await settled();

		const store = this.owner.lookup('service:store');
		const installedApp = store.peekRecord('storage-app', 697728);
		assert.ok(installedApp, 'Storage app record exists');
		assert.ok(installedApp.installedAppId, 'Storage app has installedAppId after installation');
		assert.ok(storageConfiguration.isStorageAppSelectDropdownVisible, 'Storage app dropdown is visible with installed app');
	});

	test('Selecting storage app from dropdown updates model', async function(assert) {
		assert.expect(4);
		this.modelSchema = this.store.createRecord('document-template', { state: 'active' });
		this.modelSchema.set('storageAppId', null);

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.isStorageAppSelectDropdownVisible, 'Storage app dropdown is visible');
		await storageConfiguration.storageAppDropdown.trigger();
		await settled();

		assert.equal(storageConfiguration.storageAppDropdown.options.length, 1, 'One storage app option is available');
		assert.equal(storageConfiguration.storageAppDropdown.options.objectAt(0).text.trim(), 'SharePoint Integration', 'SharePoint Integration option is available');

		await storageConfiguration.storageAppDropdown.options.objectAt(0).click();
		await settled();

		assert.equal(this.modelSchema.storageAppId, 697728, 'Model storageAppId is updated with selected app');
	});

	test('Adding storage path updates model storageConfig', async function(assert) {
		assert.expect(3);
		this.modelSchema = this.store.createRecord('document-template', { 
			storageAppId: 697728, 
			state: 'active',
			storageConfig: { storage_path: '' }
		});
		
		this.errorMessage = 'Error message';
		const validatorSpy = this.sinon.spy();
		set(this, 'validator', validatorSpy);

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.storagePathTextarea.isVisible, 'Storage path textarea is visible');

		const storagePath = 'sites/Documents/{{ticket.id}}';
		await focus('#placeholder-textarea');
		await storageConfiguration.storagePathTextarea.typeInTextarea(storagePath);
		assert.ok(validatorSpy.calledOnce, 'Validator is called after typing storage path');

		assert.equal(this.modelSchema.storageConfig.storage_path, storagePath, 'Model storageConfig.storage_path is updated');
	});

	test('Storage path textarea shows prefix from selected app', async function(assert) {
		assert.expect(2);
		this.modelSchema = this.store.createRecord('document-template', { 
			storageAppId: 697728, 
			state: 'active',
			storageConfig: { storage_path: '' }
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.storagePathTextarea.isPrefixVisible, 'Storage path prefix is visible');
		assert.equal(storageConfiguration.storagePathTextarea.prefixText.trim(), 'https://yourdomain.sharepoint.com/', 'Prefix shows selected app site URL');
	});

	test('[test-id: 61821465] Google Drive app selected shows storage root folder options and prefix', async function(assert) {
		assert.expect(3);
		this.server.storageAppIsGdrive = true;
		this.modelSchema = this.store.createRecord('document-template', {
			storageAppId: 697728,
			state: 'active',
			storageConfig: { storage_path: '' }
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.isStorageRootFolderOptionsVisible, 'Storage root folder options (My Drive, Shared Drives) are visible for Google Drive');
		await storageConfiguration.storageRootFolderMyDriveButton();
		await settled();
		assert.equal(this.modelSchema.storageRootFolder, 'my-drive', 'Selecting My Drive updates model storageRootFolder');
		assert.equal(storageConfiguration.storagePathTextarea.prefixText.trim(), 'my-drive/', 'Prefix shows my-drive/ after selecting My Drive');
		this.server.storageAppIsGdrive = false;
	});

	test('[test-id: 61821471] Google Drive Shared Drives mode: shared-drives prefix and scope toggles only (no shared drive picker list)', async function(assert) {
		assert.expect(4);
		this.server.storageAppIsGdrive = true;
		this.modelSchema = this.store.createRecord('document-template', {
			storageAppId: 697728,
			state: 'active',
			storageConfig: { storage_path: '' },
			storageRootFolder: 'my-drive'
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		await storageConfiguration.storageRootFolderSharedDrivesButton();
		await settled();

		assert.equal(this.modelSchema.storageRootFolder, 'shared-drives', 'Selecting Shared Drives updates model storageRootFolder');
		assert.equal(storageConfiguration.storagePathTextarea.prefixText.trim(), 'shared-drives/', 'Prefix shows shared-drives/ for Shared Drives');

		assert.notOk(document.querySelector('[data-test-id="shared-drives-list"]'), 'No shared drives list is rendered');
		assert.equal(
			document.querySelectorAll('.storage-root-folder-options button').length,
			2,
			'Only My Drive and Shared Drives scope toggles are shown'
		);
		this.server.storageAppIsGdrive = false;
	});

	test('Clearing storage app selection resets storage path', async function(assert) {
		assert.expect(4);
		this.modelSchema = this.store.createRecord('document-template', { 
			storageAppId: 697728, 
			state: 'active',
			storageConfig: { storage_path: 'sites/Documents/test' }
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		await storageConfiguration.storageAppDropdown.trigger();
		await settled();

		// Click clear button (allowClear is true on PowerSelectField)
		const clearButton = document.querySelector('[data-test-id="storage-app-select-dropdown"] .ember-power-select-clear-btn');
		assert.ok(clearButton, 'Clear button is present');
		
		await click(clearButton);

		assert.equal(this.modelSchema.storageAppId, null, 'Model storageAppId is cleared');
		assert.equal(this.modelSchema.storageConfig.storage_path, '', 'Model storageConfig.storage_path is reset');
		assert.notOk(storageConfiguration.storagePathTextarea.isVisible, 'Storage path textarea is hidden when no app selected');
	});

	test('[test-id: 61821468] Clearing Google Drive selection resets storageRootFolder', async function(assert) {
		assert.expect(4);
		this.server.storageAppIsGdrive = true;
		this.modelSchema = this.store.createRecord('document-template', {
			storageAppId: 697728,
			state: 'active',
			storageConfig: { storage_path: 'docs/{{ticket.id}}.pdf' },
			storageRootFolder: 'my-drive'
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		await storageConfiguration.storageAppDropdown.trigger();
		await settled();
		const clearButton = document.querySelector('[data-test-id="storage-app-select-dropdown"] .ember-power-select-clear-btn');
		await click(clearButton);

		assert.equal(this.modelSchema.storageAppId, null, 'Model storageAppId is cleared');
		assert.equal(this.modelSchema.storageConfig.storage_path, '', 'Model storageConfig.storage_path is reset');
		assert.equal(this.modelSchema.storageRootFolder, '', 'Model storageRootFolder is reset when clearing Google Drive');
		assert.notOk(storageConfiguration.storagePathTextarea.isVisible, 'Storage path textarea is hidden when no app selected');
		this.server.storageAppIsGdrive = false;
	});

	test('[test-id: 61821466] Configure Storage tab shows storage path info title and description', async function(assert) {
		assert.expect(2);
		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		const titles = document.querySelectorAll('.storage-configuration-content .storage-configuration-title');
		const descs = document.querySelectorAll('.storage-configuration-content .storage-configuration-description');
		assert.ok(
			[...titles].some((el) => el.textContent.includes(this.intl.t('fs.module_admin.document_templates.storage_configuration.storage_path_info'))),
			'Storage path info heading is shown'
		);
		assert.ok(
			[...descs].some((el) => el.textContent.includes(this.intl.t('fs.module_admin.document_templates.storage_configuration.storage_path_info_desc'))),
			'Storage path info description is shown'
		);
	});

	test('[test-id: 61821467] Default storage path hint is shown when there is no validation error', async function(assert) {
		assert.expect(1);
		this.modelSchema = this.store.createRecord('document-template', {
			storageAppId: 697728,
			state: 'active',
			storageConfig: { storage_path: 'sites/docs' }
		});
		set(this, 'errorMessage', '');

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(
			storageConfiguration.storagePathTextarea.hintText.includes(this.intl.t('fs.module_admin.document_templates.storage_configuration.storage_path_hint')),
			'Neutral hint text is shown below the path input'
		);
	});

	test('[test-id: 61821469] Selecting Google Drive sets My Drive as default storageRootFolder', async function(assert) {
		assert.expect(3);
		stubCurrentAccount({ temp_features: ['esm_gdrive_integration'] });
		this.server.storageAppsBothInstalled = true;
		this.modelSchema = this.store.createRecord('document-template', { state: 'active', storageAppId: null });

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		await storageConfiguration.storageAppDropdown.trigger();
		await settled();
		let gdriveOption;
		for (let i = 0; i < storageConfiguration.storageAppDropdown.options.length; i++) {
			const opt = storageConfiguration.storageAppDropdown.options.objectAt(i);
			if (opt.text.includes('Google Drive')) {
				gdriveOption = opt;
				break;
			}
		}
		assert.ok(gdriveOption, 'Google Drive option is listed');
		await gdriveOption.click();
		await settled();

		assert.equal(this.modelSchema.storageRootFolder, 'my-drive', 'My Drive is the default root folder scope');
		assert.equal(storageConfiguration.storagePathTextarea.prefixText.trim(), 'my-drive/', 'Prefix reflects My Drive scope');
		this.server.storageAppsBothInstalled = false;
	});

	test('[test-id: 61821470] Loaded Google Drive path splits root folder; My Drive prefix stays outside editable textarea value', async function(assert) {
		assert.expect(5);
		this.server.storageAppIsGdrive = true;
		stubCurrentAccount({ temp_features: ['esm_gdrive_integration'] });
		this.modelSchema = this.store.createRecord('document-template', {
			storageAppId: 697728,
			state: 'active',
			storageConfig: { storage_path: 'my-drive/templates/{{ticket.requester.email}}' }
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.equal(this.modelSchema.storageRootFolder, 'my-drive', 'handleStorageConfig sets storageRootFolder from path prefix');
		assert.equal(this.modelSchema.storageConfig.storage_path, 'templates/{{ticket.requester.email}}', 'handleStorageConfig sets storage_path to path after root folder');
		assert.ok(storageConfiguration.isStorageRootFolderOptionsVisible, 'Storage root folder options remain visible');

		assert.equal(storageConfiguration.storagePathTextarea.prefixText.trim(), 'my-drive/', 'Uneditable prefix is shown beside the field');
		assert.notOk(
			storageConfiguration.storagePathTextarea.textareaValue.includes('my-drive'),
			'Editable segment does not duplicate the My Drive prefix'
		);
		this.server.storageAppIsGdrive = false;
	});

	test('[test-id: 61821528] Clearing editable storage path preserves Google Drive root prefix (select-all in textarea only)', async function(assert) {
		assert.expect(5);
		this.server.storageAppIsGdrive = true;
		stubCurrentAccount({ temp_features: ['esm_gdrive_integration'] });
		this.modelSchema = this.store.createRecord('document-template', {
			storageAppId: 697728,
			state: 'active',
			storageConfig: { storage_path: 'my-drive/org/docs/{{ticket.id}}' }
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.equal(storageConfiguration.storagePathTextarea.prefixText.trim(), 'my-drive/', 'Uneditable My Drive prefix is shown');
		assert.strictEqual(
			this.modelSchema.storageConfig.storage_path,
			'org/docs/{{ticket.id}}',
			'Model holds only the editable segment after root split'
		);

		await focus('#placeholder-textarea');
		await fillIn('#placeholder-textarea', '');
		await blur('#placeholder-textarea');

		assert.strictEqual(this.modelSchema.storageConfig.storage_path, '', 'Editable segment is cleared on the model');
		assert.equal(this.modelSchema.storageRootFolder, 'my-drive', 'storageRootFolder (prefix scope) is unchanged');
		assert.equal(storageConfiguration.storagePathTextarea.prefixText.trim(), 'my-drive/', 'My Drive prefix remains after clearing the textarea');

		this.server.storageAppIsGdrive = false;
	});

	test('[test-id: 61821473] Switching storage app from SharePoint to Google Drive clears editable path and applies Google defaults', async function(assert) {
		assert.expect(4);
		stubCurrentAccount({ temp_features: ['esm_gdrive_integration'] });
		this.server.storageAppsBothInstalled = true;
		this.modelSchema = this.store.createRecord('document-template', {
			state: 'active',
			storageAppId: 697728,
			storageConfig: { storage_path: 'sites/Shared Documents/{{ticket.requester.email}}' }
		});

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		await storageConfiguration.storageAppDropdown.trigger();
		await settled();
		let gdriveOption;
		for (let i = 0; i < storageConfiguration.storageAppDropdown.options.length; i++) {
			const opt = storageConfiguration.storageAppDropdown.options.objectAt(i);
			if (opt.text.includes('Google Drive')) {
				gdriveOption = opt;
				break;
			}
		}
		await gdriveOption.click();
		await settled();

		assert.equal(
			Number(this.modelSchema.storageAppId),
			697729,
			'Model tracks Google Drive app id'
		);
		assert.equal(this.modelSchema.storageConfig.storage_path, '', 'Prior SharePoint path segment is cleared');
		assert.equal(this.modelSchema.storageRootFolder, 'my-drive', 'Google Drive defaults to My Drive scope');
		assert.equal(storageConfiguration.storagePathTextarea.prefixText.trim(), 'my-drive/', 'New Google prefix is shown');
		this.server.storageAppsBothInstalled = false;
	});

	test('[test-id: 61821458] Google Drive install from Other storage apps: affordance, gallery, refresh lists both installed apps', async function(assert) {
		assert.expect(6);
		stubCurrentAccount({ temp_features: ['esm_gdrive_integration'] });
		this.server.storageAppsWithGdriveNotInstalled = true;
		this.modelSchema = this.store.createRecord('document-template', {
			storageAppId: 697728,
			state: 'active',
			storageConfig: { storage_path: '' }
		});

		let appEventCallback;
		const onAppSelectSpy = this.sinon.spy((app, callback) => { appEventCallback = callback; });
		set(this, 'onAppSelect', onAppSelectSpy);

		await renderComponent();
		set(this, 'currentTab', { name: 'storage_configuration' });
		await settled();

		assert.ok(storageConfiguration.isAppsListVisible, 'Other storage apps section is visible when gdrive integration is enabled');
		assert.ok(storageConfiguration.isInstallGoogleDriveButtonPresent, 'Google Drive install button is present in other storage apps');

		await storageConfiguration.installGoogleDriveButton();
		assert.ok(storageConfiguration.isStorageAppModalVisible, 'Marketplace modal opens for Google Drive install');

		this.server.storageAppsWithGdriveNotInstalled = false;
		this.server.storageAppsBothInstalled = true;
		if (appEventCallback) { appEventCallback(); }
		await settled();

		assert.notOk(storageConfiguration.isStorageAppModalVisible, 'Modal closes after install callback');
		await storageConfiguration.storageAppDropdown.trigger();
		await settled();
		let labels = '';
		for (let i = 0; i < storageConfiguration.storageAppDropdown.options.length; i++) {
			labels += storageConfiguration.storageAppDropdown.options.objectAt(i).text;
		}
		assert.ok(labels.includes('SharePoint'), 'SharePoint remains in installed app list');
		assert.ok(labels.includes('Google Drive'), 'Google Drive appears in installed app list after install');

		this.server.storageAppsBothInstalled = false;
		this.server.storageAppsWithGdriveNotInstalled = false;
	});
});

