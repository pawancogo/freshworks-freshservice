import Controller from "@ember/controller";
import { action, setProperties } from "@ember/object";
import { inject as service } from "@ember/service";
import { tracked } from "@glimmer/tracking";
import { isObjectEmpty } from 'freshservice/utils/common';
import {
	GALLERY_VIEW_ID,
	GALLERY_PREREQUISITE_URL
 } from 'freshservice/constants/admin/marketplace';
import {
	NATIVE_APPS,
	NATIVE_APP_INSTALL,
	NATIVE_APP_UNINSTALL,
	NATIVE_APP_UPDATE,
	NATIVE_APP_INSTALL_REDIRECT,
	NATIVE_APP_INSTALL_PAGE,
	NATIVE_APP_INSTALL_DIRECT,
	NATIVE_APP_VERSION_UPDATE,
	MARKETPLACE_GALLERY_URL
} from "freshservice/constants/admin/marketplace";

export default class MarketplaceAppsController extends Controller {
	queryParams = ['route', 'id', 'name', 'category', 'module', 'type', 'search', 'utmSource', 'utmContent', 'utmCampaign', 'section'];

	@service fetch;
	@service router;
	@service flashMessages;
	@service intl;
	@service marketplaceAdapter;
	@service currentAccount;

	@tracked frameData;
    @tracked activeTab = "apps";
	@tracked frameUrl;
	@tracked galleryInstance;
	@tracked isLoadingFrame = false;

	marketplaceEventManager = null;
	marketplaceData = null;

	@action
	resetFrameUrl() {
		this.frameUrl = null;
	}

	@action
	beforeGalleryLoad() {
		this.setupGalleryView();
	}

	/**
	 * Setup gallery view or load native app config page inside iframe
	 */
	setupGalleryView() {
		this.initializeGalleryView();
		if (this.frameUrl) {
			this._reloadFrame(this.frameUrl);
			this.resetFrameUrl();
		}

		this._initializeMsgListeners();
	}

	_reloadFrame(url) {
		let iframe = document.getElementById(this.galleryInstance.iframeElement.id);
		if (iframe) {
			iframe.src = url;
		}
	}

    /**
	 * Initailize message listner to listen for event from native apps
	 * config views in fresh service
	 */
	_initializeMsgListeners() {
		this.messageListner = (e) => {
			if (e.data && e.data.action) {
				this.showFlashMessage(e.data);
				this._peformMarketplaceAction(e.data);
			}
		}
		window.addEventListener(
			"message",
			this.messageListner,
			false
		);
	}

    /**
	 * Initialize marketplace gallery view
	 * in options we pass keys like {namen id} which will be redirected to marketplace-adapter.js getGallery method
	 *  more keys can be added for further requirments
	 * Passing utm params in option hash since redirectToRoute method does not accept referrer hash while redirecting
	 */
	initializeGalleryView() {
		const galleryView = document.getElementById(GALLERY_VIEW_ID);

		// If initialized from legacy page, route will not be present.
		// Using route params returned by marketplace in _redirectToGallery to set route params before initializing
		this.setRouteParamValues();
		this.galleryInstance = this.marketplaceAdapter.getGallery(this.route, {
			name: this.name,
			id: this.id,
			category: this.category,
			module: this.module,
			type: this.type,
			search: this.search,
			utmSource: this.utmSource,
			utmContent: this.utmContent,
			utmCampaign: this.utmCampaign,
			section: this.section
		});

		this.isLoadingFrame = true;
		this.galleryInstance.iframeElement.onload = () => {
			//Initialize event manager on loading gallery view.
			if (this.galleryInstance.redirectUrl === this.galleryInstance.iframeElement.src) {
				this._initializeMarketplaceEventManager();
			} else {
				var iframe = this.galleryInstance.iframeElement.contentWindow;
				//Used to display spinner when navigating from in app form to galleryview
				iframe.document.addEventListener('click', (event) => {
					if (event.target.href && event.target.href.indexOf('/integrations/applications') > -1) {
						this.isLoadingFrame = true;
					}
				});
				//Used to display spinner when navigating from in app form to galleryview
				iframe.document.addEventListener('submit', () => {
					this.isLoadingFrame = true;
				});
			}
			this.isLoadingFrame = false;
		};
        //clear gallery view
		if (galleryView) {
			galleryView.innerHTML ='';
			galleryView.append(this.galleryInstance.iframeElement);
		}

	}

	triggerRedirectInsideGallery() {
		this.setRouteParamValues();
		this.galleryInstance?.redirect(this.route, {
			name: this.name,
			id: this.id,
			category: this.category,
			module: this.module,
			type: this.type,
			search: this.search,
			utmSource: this.utmSource,
			utmContent: this.utmContent,
			utmCampaign: this.utmCampaign,
			section: this.section
		});
	}

	setRouteParamValues() {
		if (!isObjectEmpty(window.galleryQueryParams)) {
			let galleryQueryParams = window.galleryQueryParams;
			setProperties(this, {
				route: galleryQueryParams.route,
				name: galleryQueryParams.name,
				id: galleryQueryParams.id,
				category: galleryQueryParams.category,
				module: galleryQueryParams.module,
				type: galleryQueryParams.type,
				search: galleryQueryParams.search,
				utmSource: galleryQueryParams.utmSource,
				utmContent: galleryQueryParams.utmContent,
				utmCampaign: galleryQueryParams.utmCampaign,
				section: galleryQueryParams.section
			})
		}
	}

	_initializeMarketplaceEventManager() {
		let { MarketplaceManager } = window;
		let adapter = {
			eventHandler: this._marketplaceEventHandler.bind(this),
			iframeId: this.galleryInstance.iframeElement.id,
			type: "galleryEventExchange",
		};
		let marketplaceEventManager = new MarketplaceManager(adapter);
		this.marketplaceEventManager = marketplaceEventManager;
		marketplaceEventManager.setupChannel();
	}
    /**
	 * Markeplace event handler used to handle events from marketplace
	 * for native app integrations
	 *
	 * @params {Object} data
	 */
	_marketplaceEventHandler(data) {
		this.marketplaceData = data;
		let {
			event_type: eventType,
			extension_name: extentionName,
			extension_id: extensionId,
			extension_type: extensionType,
			version_id: versionId,
			routechange
		} = data;

		let appDetail = NATIVE_APPS[extentionName];

		// Reset route query params if route change is triggered within gallery iframe
		if (routechange) {
			this._galleryRouteChange(routechange);
		}

		if (!appDetail) {
				//In order to seed orchestration apps and clear freshservice workflow cache on install,uninstall of the apps other than native apps.
				this.fetch.request(GALLERY_PREREQUISITE_URL, {
					method: 'PUT',
					body: {extension_name: extentionName, install: eventType === NATIVE_APP_INSTALL || eventType === NATIVE_APP_UPDATE || eventType === NATIVE_APP_VERSION_UPDATE, version_id: versionId, event_type: eventType}
				});
				// Redirect to connector apps module if connector_apps collection app was installed
				if((eventType === 'install') && window.CONNECTOR_APPS_IDS.includes(data.extension_id)) {
					window.location.href = `/a/admin/connector-apps/${extensionId}`;
				}
			return;
		}

		if (eventType === NATIVE_APP_INSTALL) {
			let installUrl = appDetail[NATIVE_APP_INSTALL];
			return this._nativeAppInstallHandler(
				installUrl
			);
		} else if (eventType === NATIVE_APP_UNINSTALL) {
			let uninstallUrl = appDetail[NATIVE_APP_UNINSTALL];
			return this._nativeAppUninstallHandler(uninstallUrl, extensionId,extensionType);
		} else if (eventType === NATIVE_APP_UPDATE) {
			let settingsUrl = appDetail[NATIVE_APP_UPDATE];
			if (settingsUrl) {
				return this._nativeAppUpdateHandler(settingsUrl);
			}
		}
		return null;
	}

	// Update old route query params in freshservice using the new query params returned by marketplace adapter
	_galleryRouteChange(routechange) {
		// Todo - check whether new and old route values are different before making updating url

		let mkpRoute = Object.keys(routechange.new).map((key) => [key, routechange.new[key]].join('=')).join('&');
		let location = this.router.location;
		location.replaceURL(`${MARKETPLACE_GALLERY_URL.replace('/a', '')}?${mkpRoute}`);

		// If gallery page is loaded directly, redirectToGallery method isnt invoked hence window.galleryQueryParams will be undefined
		// To fix that, setting window.galleryQueryParams value if its not already set
		if (isObjectEmpty(window.galleryQueryParams)) {
			window.galleryQueryParams = routechange.new;
		}
	}

	getHeaders() {
		return {
			"Content-Type": "application/json",
			"X-CSRF-Token": this.currentAccount.getCsrfToken(),
		};
	}

	_nativeAppInstallHandler(installUrl) {
		return fetch(`${installUrl}?source=marketplace_v2`, {
			method: "POST",
			headers: this.getHeaders()
		})
			.then((res) => {
				return res.json();
			})
			.then((data) => {
				this._handleAppInstallEditProcess(data);
			})
			.catch(() => this._handleFailure());
	}

	_handleAppInstallEditProcess(data) {
		let { url, action } = data;
		switch (action) {
			//Handle native apps oauth integration
			case NATIVE_APP_INSTALL_REDIRECT:
				window.location.replace(url);
				break;
			//Handlein apps integration
			case NATIVE_APP_INSTALL_PAGE:
			case NATIVE_APP_INSTALL_DIRECT:
				this._reloadFrame(
					`${url}`
				);
				break;
			default:
				this.refreshRoute();
				break;
		}
	}

	/**
	 * Uninstall native apps
	 *
	 * @param {String} uninstallUrl
	 */
	_nativeAppUninstallHandler(uninstallUrl) {
		return fetch(`${uninstallUrl}?source=marketplace_v2`, {
			method: "DELETE",
			headers: this.getHeaders(),
		})
			.then((res) => {
				return res.json();
			})
			.then(() => this._handleAppDeletionSuccess(uninstallUrl))
			.catch(() => this._handleFailure());
	}

	/**
	 * Used to display edit page for native apps which has settings option
	 *
	 * @param {String} settingsUrl
	 */
	_nativeAppUpdateHandler(settingsUrl) {
		return fetch(`${settingsUrl}?source=marketplace_v2`, {
			method: "GET",
			headers: this.getHeaders(),
		})
			.then((res) => {
				return res.json();
			})
			.then((data) => this._handleAppInstallEditProcess(data))
			.catch(this._handleFailure.bind(this));
	}

	_handleFailure() {
		this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
	}

	_handleAppDeletionSuccess() {
		this._reloadFrame(this.galleryInstance.redirectUrl);
		this.flashMessages.success(this.intl.t("fs.marketplace.application.uninstall.success"));
		//Refesh browser on CTI app deletion.since the app icon need to be reomve from the side nav bar
		if (this.marketplaceData.extension_name === 'cti-freshservice') {
			window.location.reload();
		}
	}

    /**
	 * Used to perform load gallery action or redirect the url base on iframe native app config events
	 *
	 */
	_peformMarketplaceAction(data) {
		const {action} = data;
		if (action === "load_marketplace_gallery") {
			this.initializeGalleryView();
			//Refesh browser on CTI app installtion.since the app icon need to reflect in the side nav bar
			if (this.marketplaceData
			  && this.marketplaceData.event_type === 'install'
			  && this.marketplaceData.extension_name === 'cti-freshservice'
			  && data.adminFlashes
			  && data.adminFlashes.length) {
				window.location.reload();
			}
		} else if(action === 'redirect') {
			window.location.replace(data.url);
		} else if(action === 'view_loading') {
			this.isLoadingFrame = data.value;
		} else if (action === 'send_analytics_data') {
			const {key, extension_id, app_name, type} = data.analyticsData;
			this.marketplaceAdapter.postEventToAnalytics({
				data: {
					eventType: 'track',
					key: key,
					data: {
						appId: extension_id,
						appName: app_name,
						appDisplayName: app_name,
						type: type
					}
				}
			});
		}
	}

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.marketplace.title"),
				testId: 'markeplace-title'
			}
		];
	}

  @action
	removeListners() {
		window.removeEventListener("message", this.messageListner, false);
	}

    /**
	 * Used to display flash error message from native app configurations
	 */
	@action
	showFlashMessage({adminFlashes}) {
		if (adminFlashes) {
		  adminFlashes.forEach((flash) => {
			if (flash.message) {
			  this.flashMessages[flash.type](flash.message);
			}
		  });
		}
	  }
}
