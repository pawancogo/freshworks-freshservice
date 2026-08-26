import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { reads } from 'macro-decorators';
import { handleException } from 'freshservice/utils/roles-utils';
import { MKP_ROUTE_URLS } from 'freshservice/constants/admin/document-templates/esign-settings';
import { SEARCH_PLACEHOLDERS_LIMIT } from 'freshservice/constants/admin/document-templates/form';
import { GALLERY_FRAME_ID } from 'freshservice/constants/admin/marketplace';
import { getStorageAppAdditionalInfo } from 'freshservice/utils/document-template';
import {
	STORAGE_PROVIDER_NAMES,
	STORAGE_ROOT_FOLDER_OPTIONS_CONFIG
} from 'freshservice/constants/admin/document-templates/storage-configuration';

export default class AdminDocumentTemplatesStorageConfigurationComponent extends Component {
	@service store;
	@service intl;
	@service flashMessages;
	@service marketplaceAdapter;
	@service currentAccount;

	@reads('args.currentTab') currentTab;

	marketplaceAppUrl = MKP_ROUTE_URLS.MANAGE_APPS;
	searchPlaceholdersLimit = SEARCH_PLACEHOLDERS_LIMIT;

	@tracked apps = A([]);
	@tracked showGalleryApp;
	@tracked appModalTriggerId;
	@tracked selectedApp;
	@tracked selectedStorageApp;

	constructor() {
		super(...arguments);
		this.setupMkpInstance.perform();
	}

	get isTabSelected() {
		return this.currentTab?.name === 'storage_configuration';
	}

	get isSelectedStorageAppDisabled() {
		return this.selectedStorageApp?.isDisabled;
	}

	get installedApps() {
		return this.apps.toArray().filter(({ installedAppId }) => !!installedAppId);
	}

	get nonInstalledApps() {
		return this.apps.toArray().filter(({ installedAppId, storageProviderName }) => !installedAppId && 
		/**
		 * TODO: Remove below condition during esm_gdrive_integration flag cleanup.
		 * Google Drive app should not be shown when the gdrive integration is not enabled.
		**/
		(this.isGdriveIntegrationEnabled || storageProviderName !== STORAGE_PROVIDER_NAMES.GOOGLE_DRIVE));
	}

	get zeroAppsInstalled() {
		return this.installedApps.length === 0 && this.nonInstalledApps.length > 0;
	}

	get storageRootFolderOptions() {
		return STORAGE_ROOT_FOLDER_OPTIONS_CONFIG[this.selectedStorageApp?.storageProviderName] || [];
	}

	get isGdriveIntegrationEnabled() {
		return this.currentAccount.hasTempFeature('esm_gdrive_integration');
	}

	get shouldShowNonInstalledAppsSection() {
		return this.nonInstalledApps.length > 0;
	}

	get storageAppAdditionalInfo() {
		return getStorageAppAdditionalInfo(this.selectedStorageApp, this.intl, this.args.modelSchema.storageRootFolder);
	}

	/**
	 * Handle the storage config when the tab is selected for the first time
	 * If the storage app is Google Drive and the storage path is not empty, set the storage root folder and the storage path by splitting the storage path by '/'
	 * Example:
	 * storage_path: 'my-drive/template.pdf'
	 * storage_root_folder: 'my-drive'
	 * storage_config: { storage_path: 'template.pdf' }
	 * This is done to handle the root folder scope for Google Drive.
	 * The vice versa is handled in the document template serializer.
	 */
	handleStorageConfig() {
		const storagePath = this.args.modelSchema.storageConfig?.storage_path || '';
		if (this.selectedStorageApp?.storageProviderName === STORAGE_PROVIDER_NAMES.GOOGLE_DRIVE && storagePath) {
			const storagePathParts = storagePath.split('/');
			this.args.modelSchema.set('storageRootFolder', storagePathParts[0]);
			this.args.modelSchema.set('storageConfig', { storage_path: storagePathParts.slice(1).join('/') });
		}
	}

	@(task(function*() {
		yield this.marketplaceAdapter.initializeMarketplaceManager({ page: 'documentStorage', frameId: GALLERY_FRAME_ID });
	})) setupMkpInstance;

	@(task(function * (initialLoad) {
		// Unload existing records to ensure fresh data after install
		this.store.unloadAll('storage-app');
		try {
			this.apps = yield this.store.findAll('storage-app');
			if (this.args?.modelSchema?.storageAppId) {
				this.setSelectedStorageApp();
				if (initialLoad) {
					this.handleStorageConfig();
				}
			}
		} catch (e) {
			handleException({
				errors: e?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		}
	}).drop()) getStorageApps;

	@action
	onCurrentTabSelect() {
		// Load storage apps only when the tab is selected for the first time
		if (this.isTabSelected && !this.getStorageApps.lastSuccessful) {
			this.getStorageApps.perform(true);
		}
	}

	@action
	installApp(app, event) {
		this.appModalTriggerId = `#${event.target.id}`;
		this.selectedApp = app;
		this.showGalleryApp = true;
	}

	@action
	setStorageRootFolder(value) {
		this.args.modelSchema.set('storageRootFolder', value);
	}

	@action setSelectedStorageApp() {
		this.selectedStorageApp = this.installedApps.find(option => option.id == this.args.modelSchema.storageAppId);
	}

	@action
	onChangeStorageApp() {
		this.setSelectedStorageApp();
		this.updateStoragePath("");
		this.setStorageRootFolder(this.storageRootFolderOptions?.[0]?.value || '');
	}

	@action updateStoragePath(value) {
		this.args.modelSchema.set('storageConfig', { storage_path: value });
		if (this.args.errorMessage) this.args.validator();
	}

	@action
	onChangeStoragePath(value) {
		if (this.selectedStorageApp) {
			this.updateStoragePath(value);
		}
	}

	onAppEvent() {
		this.showGalleryApp = false;
		this.getStorageApps.perform();
	}

	@action
	beforeGalleryLoad() {
		this.args?.onAppSelect(this.selectedApp, this.onAppEvent.bind(this));
	}
}
