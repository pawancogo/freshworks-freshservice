import Controller from '@ember/controller';
import { action } from "@ember/object";
import { inject as service } from "@ember/service";
import { IFRAME_CHANNEL_LIST, IFRAME_EVENTS } from "freshservice/constants/iframe";
import { tracked } from "@glimmer/tracking";
import { jsonStringify } from 'freshservice/utils/common';
import FieldUtils from 'freshservice/utils/field-utils';
import { getCustomDateFields } from 'freshservice/utils/module-view';
import MODULE_CONFIG from 'freshservice/constants/tasks/module-config';

export default class TaskGlobalSearchFilterController extends Controller {
	@tracked showComponent;
	@tracked appliedQueryHash;

	@service iframe;
	@service store;
	@service moment;

	constructor() {
		super(...arguments);
		this.iframe.registerIframeEvent(IFRAME_CHANNEL_LIST.TASK_GLOBAL_SEARCH_FILTER, {
			[IFRAME_EVENTS.SHOW_COMPONENT]: this.setShowComponent,
			[IFRAME_EVENTS.UPDATED]: this.handleParentUpdate
		});
		
		// Load filters from URL query parameter on initialization
		this.loadFiltersFromUrl();
	}
	
	/**
	 * Load filters from URL query parameter
	 * filter_options is passed as JSON string in queryHash format from parent window
	 */
	loadFiltersFromUrl() {
		const urlParams = new URLSearchParams(window.location.search);
		const filterOptionsParam = urlParams.get('filter_options');
		
		if (filterOptionsParam) {
			const queryHash = JSON.parse(decodeURIComponent(filterOptionsParam));
			if (Array.isArray(queryHash) && queryHash.length > 0) {
				this.appliedQueryHash = queryHash;
			}
		}
	}

	@action
	setShowComponent() {
		this.showComponent = true;
	}

	/**
	 * Unload view from store to ensure fresh data is fetched from API on next open
	 * This is called when filters are reset/cleared
	 */
	unloadViewFromStore() {
		const view = this.store.peekRecord(MODULE_CONFIG.moduleViewModel, MODULE_CONFIG.defaultView);
		if (view) {
			this.store.unloadRecord(view);
		}
	}

	@action
	setAppliedQueryHash(queryHashData) {
		const { queryHash, filteredFields } = queryHashData;
		let processedQueryHash;
		
		if (queryHash) {
			const customDateFields = getCustomDateFields(filteredFields || []);
			const queryHashString = jsonStringify(queryHash);
			processedQueryHash = FieldUtils.processQueryHashForAPI(
				queryHashString,
				this.moment,
				customDateFields,
				true,
				MODULE_CONFIG.module
			);
			processedQueryHash = JSON.parse(processedQueryHash);
		} else {
			processedQueryHash = [];
		}
		
		// Store queryHash for prefilling on next open
		this.appliedQueryHash = queryHash;
		
		// Unload view from store when filters are cleared (queryHash is null)
		// This ensures fresh data is fetched from API on next open
		if (queryHash === null) {
			this.unloadViewFromStore();
		}
		
		// Send processed queryHash to parent window for API call
		this.iframe.triggerEvent(IFRAME_EVENTS.UPDATED, {
			action: 'save-filters',
			data: {
				queryHash: processedQueryHash
			}
		});
	}

	@action
	handleParentUpdate(payload) {
		if (payload && payload.action === 'reset-filters') {
			this.appliedQueryHash = null;
			this.unloadViewFromStore();
		}
	}

	@action
	closeModal() {
		this.showComponent = false;
		this.iframe.triggerEvent(IFRAME_EVENTS.CLOSE);
	}
}

