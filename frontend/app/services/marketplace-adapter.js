import Ember from 'ember';
import Service, { inject as service } from "@ember/service";
import ENV from "freshservice/config/environment";
import injectScripts from 'freshservice/utils/inject-scripts';
import { tracked } from '@glimmer/tracking';
import { setProperties } from '@ember/object';
import Evented from '@ember/object/evented';
import { SCRIPTS } from 'freshservice/constants/injected-scripts';
import { INTERFACE_API_TIMEOUT } from 'freshservice/constants/admin/marketplace';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';

class InterfaceFormProperties {
	@tracked newTicket = {};
	@tracked newChange = {};
	@tracked change = {};
	@tracked newSR = {};
	@tracked ticket = {};
}

export default class MarketPlaceAdapterService extends Service.extend(Evented) {
	@service marketplaceInterfaceApi;
	@service currentAccount;
	@service currentUser;
	@service intl;
	@service marketplaceDataApi;
	@service devops;

	@tracked modalInitialised = false;
	@tracked showModal = false;
	@tracked modalData = {};
	@tracked isMarketplaceScriptInitialized = false;
	@tracked ticketTopNavAppList = [];

	@tracked marketplaceEnabled = {};
	@tracked pageContext = null;
	@tracked marketplaceManager = null;

	interfaceFormProperties = new InterfaceFormProperties();

	get domain() {
		return (ENV.environment === 'development') ? `http://${this.currentAccount.full_domain}:4000` : `https://${this.currentAccount.full_domain}`;
	}

	_injectFreshParent() {
		// eslint-disable-next-line
		if (!Ember.testing) {
			return injectScripts({ src: ENV.marketplaceFreshParentUrl, id: SCRIPTS.mkpjs });
		}
		// Added below for tests to work
		return Promise.resolve();
	}

	/**
	 * _onScriptLoadError - called when failed to initialize marketplace manager instance.
	 */
	_onScriptLoadError(e) {
		window.console.log("Marketplace Manager Failed to Load", e);
	}

	_interfaceService(args) {
		try {
			// using interfaceServiceOptionsCB to get the current page and context when navigating via pjax
			let options = this.pageContext;
			let interfaceMap = MarketplaceConstants.interfaceNameMap[options.page];

			if (interfaceMap == null) { //TODO: need to fix options.page
				return Promise.reject({ error: this.intl.t("fs.marketplace.errors.invalidModule") });
			}

			if (!interfaceMap.methods.includes(args.method)) {
				return Promise.reject({ error: this.intl.t("fs.marketplace.errors.invalidAttr") });
			}

			let response = this.marketplaceInterfaceApi[args.method](
				args,
				options.page
			);

			if (response && typeof response.then === 'function') {
				return response;
			}

			if (response && response.error) {
				return Promise.reject({ error: response.error });
			}

			return Promise.resolve(response);
		} catch (e) {
			return {};
		}
	}

	_dataService(attribute) {
		try {
			// using dataServiceOptionsCB to get the current page and context when navigating via pjax
			let options = this.pageContext;
			let response = this.marketplaceDataApi.getData(attribute, options.page, options.context);
			if (response.error) {
				return Promise.reject({ message: response.error });
			}
			return Promise.resolve(response);
		} catch (e) {
			return {};
		}
	}

	/**
	 * initializeMarketplace - initialize the mkpAdapter object with a new instance of marketplaceManager
	 * marketplaceManager - fetched from freshparent
	 */
	_initializeMarketplace(options) {
		this.pageContext = options;
		let mkpAdapter = {
			Promise: Promise,
			csrfToken: this.currentAccount.getCsrfToken(),
			apiKey: this.currentAccount.mkp_api_key,
			authToken: this.currentAccount.auth_token,
			region: this.currentAccount.mkp_region,
			product: "freshservice",
			page: options.page || 'full_page',
			accountID: this.currentAccount.id,
			domain: this.domain,
			org: `https://${this.currentAccount.organisation_domain}/`,
			interceptableEvents: [],
			events: this.getEvents(options.page || ''),
			galleryURL: window.location.origin + '/a/admin/marketplace/gallery',
			interceptTimeout: INTERFACE_API_TIMEOUT,
			overlays: MarketplaceConstants.OVERLAYS,
			locations: MarketplaceConstants.LOCATIONS,
			locale: this.currentUser.userData.language,
			pod: this.currentAccount.pod,
			account: this.currentAccount.id,
			tenant: this.currentAccount.tenant_id,
			iframeID: options.frameId,
			sku: this.getMarketplaceSku(),
			theme: this.currentUser.themePreference,
			/**
			 *  ajax - internal method to perform a ajax call
			 */
			ajax: (options) => {
				// type and data sent from freshparent needs to be asigned to method and body options of fetch
				// since options sent from freshparent are compatible to ajax, we are using fetch in freshservice so modifying the option keys to support fetch
				options['method'] = options.type;
				options['body'] = options.data;
				return fetch(options.url, options)
					.then(async (response) => {
						let resp = await response?.json();
						if (response.ok) {
							//TODO --> Need to be removed once marketplace team given new method to get installed_application_id
							if(options.url.indexOf('api/v1/installations') > -1) {
								this.devops.devopsApps = resp;
							}
							return resp;
						} else {
							let responseText = JSON.stringify(resp);
							resp['responseText'] = responseText;
							return Promise.reject(resp);
						}
					}).catch((error) => {
						return Promise.reject(error)
					});
			},

			interface: this._interfaceService.bind(this),
			getAttribute: this._dataService.bind(this)
		};

		if (this.currentAccount.workspace_level_app_installation_enabled) {
			mkpAdapter.workspaceIds = this.currentUser.workspaceIds || [];
		}

		const { MarketplaceManager } = window;

		try {

			let marketplaceManager = new MarketplaceManager(mkpAdapter);

			setProperties(this, {
				marketplaceManager,
				isMarketplaceScriptInitialized: true,
			});
			this.getAppCountForTktTopNavApps();
			this.trigger('marketplaceReady', true);
		} catch (e) {
			this.isMarketplaceScriptInitialized = false;
		}

		return this.marketplaceManager;
	}

	setInterfaceProperties(page, key, value) {
		this.interfaceFormProperties[page][key] = value;

		// Assigning the prop itself, will trigger an update for tracked property.
		this.interfaceFormProperties[page] = this.interfaceFormProperties[page]; // eslint-disable-line
	}

	initializeFreshParent() {
		return this._injectFreshParent()
			.catch(this._onScriptLoadError.bind(this));
	}

	initializeMarketplaceManager(options) {
		return this.initializeFreshParent()
			.then(() => this._initializeMarketplace(options));
	}

	getGallery(route, option) {
		return this.marketplaceManager.getGallery({ encryptedParam: this.currentAccount.encryptedParam, initialRoute: route || 'installed_apps', option: route ? option : null });
	}

	getApps(location) {
		return this.marketplaceManager.getApps?.(location);
	}

	postEventToAnalytics(payload) {
		return this.marketplaceManager.postEventToAnalytics?.(payload);
	}

	getEvents(page) {
		if (page != '' && MarketplaceConstants.eventMap[page]) {
			return Object.values(MarketplaceConstants.eventMap[page]);
		} else {
			return [];
		}
	}

	getAppCountForTktTopNavApps() {
		this.getApps({ location: 'ticket_top_navigation' })?.then((apps) => {
			this.ticketTopNavAppList = apps;
		})
	}


	/**
	 *
	 * Eg: client.interface.trigger("setValue", {id: "reply", field: "cc", value: ["andrea@freshservice.com"]});
	 *
	 * @param page - app location (Eg: 'ticket')
	 * @param actionName - type of api (Eg: 'setValue')
	 * @param apiOptions - contains field, subField, fieldValue, position, replace
	 * 			field - first level field name mentioned in api usually corresponds to 'id' key (Eg: 'reply')
	 * 			subField - additional field sent from api (Eg: 'cc')
	 * 			fieldValue - value sent from api (Eg: '["andrea@freshservice.com"]')
	 */
	triggerAction(page, actionName, apiOptions) {
		let { property, value } = MarketplaceConstants.interfaceActions[actionName];
		apiOptions.fieldValue && (value = apiOptions.fieldValue);
		if (apiOptions.subField) {
			this.setInterfaceProperties(page, `${apiOptions.field}-${apiOptions.subField}-${property}`, value);
		} else {
			this.setInterfaceProperties(page, `${apiOptions.field}-${property}`, value);
		}
		// TODO : Need to refactor this to handle interface type automatically
		if (actionName == "setOptions") {
			this.trigger(MarketplaceConstants.emitableEvents[actionName], apiOptions.field, value);
		} else if (MarketplaceConstants.commonEmitableEventActions.includes(actionName)) {
			this.trigger(MarketplaceConstants.emitableEvents[actionName], apiOptions);
		} else {
			if (MarketplaceConstants.setSubmitBtnOptionApis.includes(apiOptions.field)) {
				this.trigger(MarketplaceConstants.emitableEvents.setSubmitBtnOptions, actionName, value);
			} else {
				this.trigger(MarketplaceConstants.emitableEvents.interfaceValue, apiOptions, actionName);
			}
		}
	}

	publishEvent(event) {
		return this.marketplaceManager?.trigger(event);
	}

	// reinitializing InterfaceFormProperties on every reroute to clear data set for previously visited page
	clearMkpAdaterProperties() {
		this.interfaceFormProperties = new InterfaceFormProperties();
		this.pageContext = null;
		this.isMarketplaceScriptInitialized = false;
	}

	getMarketplaceSku() {
		const accountSku = this.currentAccount.cloudType?.name || this.currentAccount.mode;
		const isD42Enabled = this.currentAccount.hasTempFeature('itam_powered_from_device42');
		
		if (accountSku === 'itsm' && isD42Enabled && this.currentAccount.cloudType?.name !== 'esm') {
			return `freshservice_${accountSku}_d42`;
		}
		
		return `freshservice_${accountSku}`;
	}
}
