import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { isPresent, isEmpty } from '@ember/utils';
import { inject as service } from '@ember/service';

import FieldUtils from 'freshservice/utils/field-utils';
import { jsonStringify, conditionalLogger } from 'freshservice/utils/common';
import { getCustomDateFields, moduleListPageFeatures } from 'freshservice/utils/module-view';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';

import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import {
	TOOLTIP_DELAY,
	PREV_BTN_CLASS,
	NEXT_BTN_CLASS,
	LEFT_DIRECTION,
	RIGHT_DIRECTION,
	DEFAULT_ORDER_BY,
	DEFAULT_ORDER_TYPE,
	DEFAULT_PER_PAGE } from 'freshservice/constants/app-components/adjacent-items';

export default class AppComponentsTcprCommonAdjacentItemsComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service moment;
	@service flashMessages;
	@service currentAccount;
	@service('module-fields') moduleFieldsService;
	@service('keyboard-shortcuts.pcr-details') pcrDetailsShortcutsService;

	@tracked nextItem = null;
	@tracked previousItem = null;
	@tracked nextItemAvailable = false;
	@tracked previousItemAvailable = false;

	module = null;
	moduleName = null;
	moduleService = null;
	tooltipDelay = TOOLTIP_DELAY;
	prevButtonClass = PREV_BTN_CLASS;
	nextButtonClass = NEXT_BTN_CLASS;

	get model() {
		return this.args.model;
	}

	get moduleConfig() {
		return this.args.moduleConfig;
	}

	get pageParams() {
		return this.moduleService?.pageParamsPrefFromStorage || {};
	}

	get currentOrderBy() {
		return this.pageParams.order_by || DEFAULT_ORDER_BY;
	}

	get currentOrderType() {
		return this.pageParams.order_type || DEFAULT_ORDER_TYPE;
	}

	get currentPerPage() {
		return this.pageParams.per_page || DEFAULT_PER_PAGE;
	}

	get adjacentItemsValues() {
		return this.moduleService?.adjacentItemsList || {};
	}

	get currentPage() {
		return +(this.adjacentItemsValues.page) || 1;
	}

	get currentPageLength() {
		return this.adjacentItemsValues.resourceList?.length;
	}

	get currentFilterWorkspaceId() {
		return +this.adjacentItemsValues.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID;
	}

	get currentViewSelected() {
		return this.moduleService?.viewSelectedFromStorage?.[this.moduleConfig.viewIdKey] || this.moduleConfig.defaultView;
	}

	get currentViewQueryHash() {
		if (isEmpty(this.moduleService?.viewQueryHashFromStorage)) return '';
		return jsonStringify(this.moduleService?.viewQueryHashFromStorage);
	}

	get currentViewAdvancedQueryHash() {
		if (isEmpty(this.moduleService?.viewAdvancedQueryHashFromStorage)) return '';
		return jsonStringify(this.moduleService?.viewAdvancedQueryHashFromStorage);
	}

	get isWorkspaceApplicable() {
		return this.currentAccount.isMultiWorkspaceMode && !this.moduleConfig.workspaceNotApplicable;
	}

	get adjacentItemTasksRunning() {
		return this.generatePrevNextListTask.isRunning || this.fetchAdjacentItemsTask.isRunning || this.fetchAdjacentPageTask.isRunning;
	}

	get prevAdjacentItemClass() {
		return (!this.adjacentItemTasksRunning && (isPresent(this.previousItem) || this.previousItemAvailable))
			? `${this.prevButtonClass}`
			: `${this.prevButtonClass} disabled`;
	}

	get nextAdjacentItemClass() {
		return (!this.adjacentItemTasksRunning && (isPresent(this.nextItem) || this.nextItemAvailable))
			? `${this.nextButtonClass}`
			: `${this.nextButtonClass} disabled`;
	}

	get moduleListPageFeatures() {
		return moduleListPageFeatures(this.moduleConfig.module, this.currentAccount);
	}

	get hasAdvancedFiltersFeature() {
		return this.moduleListPageFeatures?.hasSearchPlatformSupport && this.moduleListPageFeatures.hasAdvancedFiltersFeature;
	}

	constructor() {
		super(...arguments);

		// If adjacent items should be disabled, no need to setup the NavList.
		if(this.args.disableAdjItem) return;

		// Setup task.
		this.setupModuleServiceAndInitTask.perform();
	}

	/***
	 * @name generatePrevNextListTask
	 * @params {object} adjacentItemsStorageValue - local storage value of adjacent list.
	 * @description - finds and populate the adjacent items of current item based on the LS values.
	 * ***/
	@task(function* generatePrevNextListTask(adjacentItemsStorageValue) {
		const adjList = adjacentItemsStorageValue.resourceList;
		const hasNextPage = adjacentItemsStorageValue.hasNextPage;

		if(isPresent(adjList) && adjList.includes(this.model.displayId)) {
			// Adjacent list local storage present in FE and
			// current item present within the Adjacent list.
			let currentItemIndex = adjList.indexOf(this.model.displayId);

			if (currentItemIndex !== 0 && currentItemIndex !== this.currentPageLength - 1) {
				// current item not present in the edges of Adjacent list.
				this.nextItem = adjList[currentItemIndex + 1];
				this.previousItem = adjList[currentItemIndex - 1];
			} else {
				// current item present in the edges of Adjacent list.

				if(currentItemIndex == 0) {
					this.nextItem = adjList[currentItemIndex + 1];

					if(this.currentPage !== 1) {
						// Need to fetch prev page on demand.
						this.previousItemAvailable = true;
					} else {
						// No previous item available.
						this.previousItem = null;
						this.previousItemAvailable = false;
					}
				} else {
					this.previousItem = adjList[currentItemIndex - 1];

					if(hasNextPage) {
						// Need to fetch next page on demand.
						this.nextItemAvailable = true;
					} else {
						// No next item available.
						this.nextItem = null;
						this.nextItemAvailable = false;
					}
				}
			}
		} else {
			// Adjacent list local storage not present in FE or
			// current item not present in the Adjacent list.
			yield this.fetchAdjacentItemsTask.perform();
		}
	}).drop() generatePrevNextListTask;

	/*** 
	 * @name fetchAdjacentItemsTask
	 * @params none.
	 * @description - Makes BE API to fetch the adjacent items of current item based on all valid accessible items view.
	 * ***/
	@task(function* fetchAdjacentItemsTask() {
		yield this.model.adjacentItems().then((resp) => {
			if (resp) {
				this.previousItem = resp.previous_item;
				this.nextItem = resp.next_item;
			}
		}).catch((err) => {
			handleFormSubmitFailure(this.flashMessages, this.intl, err);
		});
	}).drop() fetchAdjacentItemsTask;

	/*** 
	 * @name fetchAdjacentPageTask
	 * @params {number} adjacentPage - page number of the filter that needs to be fetched from BE.
	 * @params {fn} afterCallback - callback to be processed at end of the task.
	 * @description - Makes BE API to fetch the adjacent page items of current item based on current agent filter.
	 * ***/
	@task(function* fetchAdjacentPageTask(adjacentPage, afterCallback = null) {
		try {
			let url = `${this.moduleConfig.apiViewIdKey}=${this.currentViewSelected}&order_by=${this.currentOrderBy}&order_type=${this.currentOrderType}&only=adjacent_items&per_page=${this.currentPerPage}`;

			adjacentPage && (url += `&page=${adjacentPage}`);
			this.isWorkspaceApplicable && (url += `&workspace_id=${this.currentFilterWorkspaceId}`);

			if (this.hasAdvancedFiltersFeature && this.currentViewAdvancedQueryHash) {
				url += `&advanced_query_hash=${FieldUtils.processAdvancedQueryHashForAPI(this.currentViewAdvancedQueryHash, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]), false, this.module)}`;
			}
			else {
				url += `&query_hash=${FieldUtils.processQueryHashForAPI(this.currentViewQueryHash, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]))}`;
			}

			// Get adjacent pages list.
			let response = yield this.fetch.request(`${this.moduleName}?${url}`, {});

			// Handle response.
			let models = response?.[this.moduleName] || [];
			if(models.length) {
				let hasNext = response?.meta?.has_next;

				// Populate/Reset the adj keys with latest page data in LS.
				let latestAdjacentListHash = {
					resourceList: models?.map((obj) => +obj.display_id),
					page: adjacentPage,
					hasNextPage: hasNext || false
				}
				this.isWorkspaceApplicable && (latestAdjacentListHash.workspaceId = this.currentFilterWorkspaceId);
				this.moduleService.adjacentItemsList = latestAdjacentListHash;

				// process the afterCallback hook for page navigation.
				afterCallback?.();
			} else {
				// This would be triggered if the FE LS has stale data.
				// i.e., like items in next/prev page are deleted, it's handled here.
				this.resetAdjacentValues(adjacentPage);
			}
		} catch (error) {
			conditionalLogger.log('Fetch adjacent page failed: ', error);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop() fetchAdjacentPageTask;

	/*** 
	 * @name setupModuleServiceAndInitTask
	 * @description - module based setup and inits prevNextList data setup flow and does shortcuts context.
	 * ***/
	@task(function* setupModuleServiceAndInitTask() {
		this.module = this.moduleConfig.module;
		this.moduleName = this.moduleConfig.modulePlural;
		this.moduleService = getOwner(this).lookup(`service:${this.moduleName}`);

		yield this.generatePrevNextListTask.perform(this.adjacentItemsValues);

		this.pcrDetailsShortcutsService.context = {
			navigateNextPage: () => this.nextItem && this.args.navigateItem(this.nextItem),
			navigatePrevPage: () => this.previousItem && this.args.navigateItem(this.previousItem)
		};
	}).drop() setupModuleServiceAndInitTask;

	@action
	updateAdjacentLSValues(direction) {
		let existingValues = this.moduleService.adjacentItemsList;
		let latestAdjacentListHash = { resourceList: existingValues.resourceList };

		if(direction === RIGHT_DIRECTION) {
			// When the API fails while fetching next page, reset hasNextPage to false.
			// This avoids agent doing same operation again and again. 
			latestAdjacentListHash.page = existingValues.page;
			latestAdjacentListHash.hasNextPage = false;
		} else {
			// When the API fails while fetching previous page, reset page to 1.
			// This avoids agent doing same operation again and again.
			latestAdjacentListHash.page = 1;
			latestAdjacentListHash.hasNextPage = existingValues.hasNextPage;
		}

		this.isWorkspaceApplicable && (latestAdjacentListHash.workspaceId = existingValues.workspaceId);
		this.moduleService.adjacentItemsList = latestAdjacentListHash;
	}

	@action
	resetAdjacentValues(adjacentPage) {
		if(this.currentPage < adjacentPage) {
			// next page we tried to fetch is not available in DB.
			this.nextItem = null;
			this.nextItemAvailable = false;
			this.updateAdjacentLSValues(RIGHT_DIRECTION);
		} else {
			// prev page we tried to fetch is not available in DB.
			this.previousItem = null;
			this.previousItemAvailable = false;
			this.updateAdjacentLSValues(LEFT_DIRECTION);
		}
	}

	@action
	setNextItemCallback() {
		this.nextItem = this.adjacentItemsValues.resourceList?.[0];
		this.nextItem && this.args.navigateItem(this.nextItem);
	}

	@action
	setPreviousItemCallback() {
		this.previousItem = this.adjacentItemsValues.resourceList?.[this.currentPageLength - 1];
		this.previousItem && this.args.navigateItem(this.previousItem);
	}

	@action
	navigateToItem(direction) {
		if(direction === RIGHT_DIRECTION) {
			this.nextItem
				? this.args.navigateItem(this.nextItem)
				: this.fetchAdjacentPageTask.perform(this.currentPage + 1, this.setNextItemCallback);
		} else {
			this.previousItem
				? this.args.navigateItem(this.previousItem)
				: this.fetchAdjacentPageTask.perform(this.currentPage - 1, this.setPreviousItemCallback);
		}
	}
}
