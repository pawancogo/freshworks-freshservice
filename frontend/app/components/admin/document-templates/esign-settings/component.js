import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { htmlSafe } from '@ember/template';
import { task } from 'ember-concurrency';
import { getStickyTopOffset } from 'freshservice/utils/common';
import { GALLERY_FRAME_ID } from 'freshservice/constants/admin/marketplace';
import { ESIGN_PROVIDER_FIELD_OPTIONS,
		API_URLS,
		MKP_ROUTE_URLS,
		getEsignProviderGroupOptions,
		NATIVE_APP,
		APP_TYPES
	} from 'freshservice/constants/admin/document-templates/esign-settings';
import { workspaceIdFromUrl } from 'freshservice/utils/document-template';
import { handleException } from 'freshservice/utils/roles-utils';

export default class AdminDocumentTemplatesEsignSettingsComponent extends Component {
	@service currentAccount;
	@service currentUser;
	@service store;
	@service fetch;
	@service intl;
	@service flashMessages;
	@service marketplaceAdapter;
	@service documentTemplates;

	@tracked providerOptions;
	@tracked installedApps = [];
	@tracked nonInstalledApps;
	@tracked esignProviderGroupOptions = [];
	@tracked appModalTriggerId;
	@tracked showWhatsNewInfoModalTriggerId;
	@tracked providerChangeConfirmModalTriggerId;
	@tracked showGalleryApp = false;
	@tracked showWhatsNewInfoModal = false;
	@tracked providerChangeConfirmModal = false;
	@tracked selectedEsignProvider = {}; // Temporary variable to hold the currently selected (unsaved) e-sign provider
	@tracked savedEsignProvider = {}; // Holds the saved e-sign provider (data persisted in DB)

	esignProviderFieldOptions = ESIGN_PROVIDER_FIELD_OPTIONS;
	currentWorkspaceId = workspaceIdFromUrl();
	marketplaceAppUrl = MKP_ROUTE_URLS.MANAGE_APPS;

	get stickyTop() {
		return getStickyTopOffset(64);
	}

	get showUpdateNote() {
		return this.installedApps.some(app => app.showUpgrade);
	}

	get isEsignProviderFieldDependentApiIsRunning() {
		return this.getEsignApps.isRunning || this.getDefaultEsignProvider.isRunning || this.setupMkpInstance.isRunning;
	}

	get selectedAppType() {
		return this.selectedEsignProvider?.esign_app_id == NATIVE_APP.id ? APP_TYPES[0] : APP_TYPES[1];
	}

	get selectedEsignProviderData() {
		return this.esignProviderGroupOptions.find(option => option.id == this.selectedEsignProvider.esign_app_id);
	}

	get savedEsignProviderData() {
		return this.esignProviderGroupOptions.find(option => option.id == this.savedEsignProvider.esign_app_id);
	}

	get isSavedEsignProviderDisabled() {
		return this.savedEsignProviderData?.isDisabled;
	}

	constructor() {
		super(...arguments);
		this.getEsignApps.perform();
		this.getDefaultEsignProvider.perform();
		this.setupMkpInstance.perform();
	}

	@(task(function * () {
		// Unload existing records to ensure fresh data after install/update/uninstall
		this.store.unloadAll('esign-app');
		yield this.store.findAll('esign-app')
		.then(response => {
			const esignApps = response.toArray();
			const installedApps = [];
			const nonInstalledApps = [];
			const providerGroups = getEsignProviderGroupOptions(this.intl);

			esignApps.forEach(app => {
				if (app.installedAppId) {
					installedApps.push(app);
				} else {
					nonInstalledApps.push(app);
				}
			});

			this.installedApps = installedApps;
			this.nonInstalledApps = nonInstalledApps;
			// Set custom app options after filtering out non-upgraded apps
			providerGroups[1].options = installedApps.filter(app => !app.showUpgrade);
			this.providerOptions = providerGroups;
			this.esignProviderGroupOptions = [...this.providerOptions[0].options, ...this.providerOptions[1].options];
		})
		.catch((e) => {
			this.handleError(e);
		});
	})) getEsignApps;

	@(task(function * () {
		yield this.documentTemplates.fetchDefaultEsignProvider.perform()
		.then(response => {
			this.savedEsignProvider = {...response};
			this.selectedEsignProvider = {...response};
		}).catch((e) => {
			this.handleError(e);
		});
	})) getDefaultEsignProvider;

	@(task(function * () {
		yield this.fetch.request(
			this.intl.formatMessage(API_URLS.GET_DEFAULT_ESIGN_PROVIDER_URL, {workspaceId: this.currentWorkspaceId}),
			{ 
				method: 'PATCH',
				body : { esign_app_id: Number(this.selectedEsignProvider?.esign_app_id) },
			}
		)
		.then(() => {
			this.savedEsignProvider = {...this.selectedEsignProvider};
			this.providerChangeConfirmModal = false;
			this.flashMessages.success(this.intl.t('fs.module_admin.document_templates.esign_settings.provider_update_success'));
		}).catch((e) => {
			let error = e;
			if(e?.error === 'invalid_or_disabled_esign_provider') {
				error = {
					errors: [{
						message: htmlSafe(this.intl.t('fs.module_admin.document_templates.esign_settings.esign_disabled_error', {app_name: this.selectedEsignProviderData.name}))
					}]
				};
			}
			this.handleError(error);
		});
	})) setWSDefaultEsignProvider;

	@(task(function*() {
		yield this.marketplaceAdapter.initializeMarketplaceManager({ page: 'eSignatureApps', frameId: GALLERY_FRAME_ID });
	})) setupMkpInstance;

	handleError(e) {
		handleException({
			errors: e?.errors || [],
			fallbackLocaleKey: 'fs.errors.something_went_wrong',
			flashMessages: this.flashMessages,
			intl: this.intl
		});
	}

	@action
	onEsignProviderDropdownInsert(element) {
		this.providerChangeConfirmModalTriggerId = `#${element.querySelector('div[formserv-field-name="esign_app_id"]').id}`;
	}

	@action
	onProviderChange(providerData) {
		this.selectedEsignProvider = { ...providerData }; // Assigning here to ensure selectedEsignProviderData reflects the updated value
		this.providerChangeConfirmModal = true;
	}

	/*
	* On cancelling eSign provider change, reset selection to the already saved provider
	*/
	@action
	cancelProviderChange() {
		this.selectedEsignProvider = { ...this.savedEsignProvider };
	}

	@action
	saveProviderChange() {
		this.setWSDefaultEsignProvider.perform();
	}

	/*
	* Load the selected app into the modal during install and edit settings button click
	*/
	@action
	loadApp(app, e) {
		this.appModalTriggerId = `#${e.target.id}`;
		this.selectedApp = app;
		this.showGalleryApp = true;
	}

	/*
	* Load the selected app into the modal during update click in the confirmation popup
	*/
	@action
	updateApp() {
		this.showWhatsNewInfoModal = false;
		this.loadApp(this.selectedApp, {target: `whats-new-${this.selectedApp.id}`});
	}

	@action
	showWhatsNew(app, e) {
		this.selectedApp = app;
		this.showWhatsNewInfoModalTriggerId = `#${e.target.id}`;
		this.showWhatsNewInfoModal = true;
	}

	@action
	beforeGalleryLoad() {
		this.args?.onAppSelect(this.selectedApp, this.onAppEvent.bind(this));
	}

	onAppEvent() {
		this.showGalleryApp = false;
		this.getEsignApps.perform();
	}
}
