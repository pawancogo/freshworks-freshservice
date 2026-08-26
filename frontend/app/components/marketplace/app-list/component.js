import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { isPresent } from '@ember/utils';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';

export default class MarketplaceAppList extends Component {
	@service marketplaceAdapter;
	@service flashMessages;
	@service intl;
	@service currentAccount;
	@service marketplaceAppsFilter;

	@tracked marketplaceApps = null;
	@tracked allWorkspaceApps = [];
	@tracked loadMarketplaceApps = false;

	/**
	 * `isEventHooked` :: This variable serves the purpose of ensuring safe event handling and
	 * preventing unintentional erroneous call to `.off()' in the `willDestroy()`,
	 * with the callback fn that is not hooked using `.on()` at all.
	 *
	 * Ex:
	 * During the page load, until the mkpAdapter is ready, the `initMarketplaceApps()`
	 * is called via `.on('marketplaceReady', x)` hook.
	 * 		--> Ex: args.mkpPlaceholder = 'ticket_requester_info', 'ticket_background', 'ticket_sidebar'
	 *
	 * However, once the page load is complete and mkpAdapter is ready, the `this.initMarketplaceApps()`
	 * will be called directly, WITHOUT the `.on()` hook.
	 *  	--> Ex: args.mkpPlaceholder = 'ticket_top_navigation' when More quick action is
	 * clicked
	 *
	 * But in the `willDestroy()` function, invoking .off() with a callback that is not hooked
	 * via its corresponding .on() hook will result in an error !!
	 *
	 * So, `isEventHooked` variable will be safely used to conditionally invoke `.off()`
	 * in the `willDestroy()`.
	 */
	@tracked isEventHooked = false;

	constructor() {
		super(...arguments);
		if (this.marketplaceAdapter.isMarketplaceScriptInitialized) {
			this.initMarketplaceApps();
		} else {
			this.marketplaceAdapter.on?.('marketplaceReady', this, this.initMarketplaceApps);
			this.isEventHooked = true;
		}
	}

	get customMkpWidth() {
		const MODAL_CONST = MarketplaceConstants.INTERFACE_OPTS.modalConfig.modal;
		let customWidth = isPresent(this.marketplaceAdapter.modalData.width) && parseInt(this.marketplaceAdapter.modalData.width);
		((customWidth > MODAL_CONST.widthHigherLimit) || (customWidth < MODAL_CONST.widthLowerLimit)) && (customWidth = null);

		return customWidth;
	}

	get marketplaceShowModalClassNames() {
		const base = 'marketplace-side-modal';
		return this.marketplaceAdapter.modalData.fullHeight
			? `${base} marketplace-side-modal-full-height`
			: base;
	}

	initMarketplaceApps() {
		this.getAppsByPlaceholder({ location: this.args.mkpPlaceholder }).then(appLists => {
			this.allWorkspaceApps = appLists;
			this.filterAndSetMarketplaceApps();
		});
	}

	filterAndSetMarketplaceApps() {
		this.loadMarketplaceApps = false;

		const params = {
			apps: this.allWorkspaceApps,
			workspaceId: this.args.workspaceId,
			placeholder: this.args.mkpPlaceholder
		}
		const wsApps = this.marketplaceAppsFilter.filterWorkspaceApps(params);
		let filteredApps = this.marketplaceAppsFilter.filterConnectorApps(wsApps);

		const transformApps = this.args.transformApps;
		if (typeof transformApps === 'function') {
			filteredApps = transformApps(filteredApps) ?? filteredApps;
		}

		/*
		* All Marketplace::App components should re-initialize whenever the workspace or
		* template changes. Ember reuses previously rendered instances if their object
		* references remain the same across renders, which prevents components from being
		* destroyed and recreated. Cloning each app creates new object references, so Ember
		* destroys the old instances and reconstructs new ones, thereby triggering
		* proper re-initialization.
		*/
		this.marketplaceApps = filteredApps.map(app => ({...app}));
		this.marketplaceAdapter.marketplaceEnabled[this.args.page] = true;

		const appsPresent = this.marketplaceApps.length > 0;
		this.loadMarketplaceApps = appsPresent;

		this.args.onAppLoad?.(appsPresent);
	}

	getAppsByPlaceholder(filter) {
		return this.marketplaceAdapter.getApps(filter).then((apps) => {
			return apps;
		});
	}

	@action
	updateAppList() {
		this.filterAndSetMarketplaceApps();
	}

	@action
	cancelShowConfirm() {
		this.marketplaceAdapter.showModal = false;
		this.marketplaceAdapter.modalData.element = {};
		this.marketplaceAdapter.modalData.reject({ message: this.marketplaceAdapter.modalData.cancelLabel });
	}

	@action
	submitConfirmAction() {
		this.marketplaceAdapter.modalData.resolve({ message: this.marketplaceAdapter.modalData.saveLabel });
		this.marketplaceAdapter.showModal = false;
		this.marketplaceAdapter.modalData.element = {};
	}

	@action
	onShowModalClose() {
		this.marketplaceAdapter.showModal = false;
		this.marketplaceAdapter.publishEvent({type: MarketplaceConstants.eventMap[this.args.page]['mkpModalClose'], data: {}});
	}

	@action
	onMkpModalInsert() {
		if(this.customMkpWidth) {
			const modalElements = document.querySelectorAll('.marketplace-side-modal');
			modalElements.forEach(modalElem => { (modalElem && (modalElem.style.width = `${this.customMkpWidth}%`)) });
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.isEventHooked && this.marketplaceAdapter.off?.('marketplaceReady', this, this.initMarketplaceApps);
	}
}
