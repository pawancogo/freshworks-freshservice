import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { assert } from '@ember/debug';
import { FREDDY_SUGGESTIONS_CONFIG_BY_MODULE, SUMMARY_MODAL_CONFIG_BY_MODULE, LINKED_ASSOCIATIONS } from 'freshservice/constants/common/freddy-suggestions/suggestions';

const MAX_SUGGESTIONS = 5;

/**
 * ModuleFreddySuggestionsComponent is responsible for managing and displaying
 * Freddy's similar suggestions for TCPR. It handles fetching, filtering,
 * and selecting suggestions, as well as showing or hiding the "Show Older Suggestions" button.
 *
 * @class ModuleFreddySuggestionsComponent
 * @extends Component
 * @param {Object} similarSuggestions - Service to fetch similar suggestions.
 * @param {Object} flashMessages - Service to display flash messages.
 * @param {Object} intl - Service for internationalization.
 * @param {Object} currentUser - Service to used in FREDDY_SIMILAR_SUGGESTIONS_CONFIG.
 * @param {Object} currentAccount - Service to used in FREDDY_SIMILAR_SUGGESTIONS_CONFIG.
 * @param {Object} store - Service to interact with the Ember Data store.
 */
export default class ModuleFreddySuggestionsComponent extends Component {
	@service similarSuggestions;
	@service flashMessages;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service store;

	@tracked suggestionsList = A([]);
	@tracked selectedList = A([]);
	@tracked selectedLinkedAssociationTab = null;
	@tracked summaryCarouselConfig;
	@tracked showDetailsModal = false;
	@tracked showLinkedAssociations = false;
	@tracked currentPosition = 0;
	@tracked fetchedSuggestionsIDs = [];
	@tracked isShowOlderSuggestionsClicked = true;

	/**
	 * Computes the state of the "Select All" checkbox.
	 *
	 * @readonly
	 * @memberof ModuleFreddySuggestionsComponent
	 * @returns {Object}
	 */
	get selectAllState() {
		return {
			value: this.selectedList.length === this.filteredSuggestionsList.length,
			indeterminate:
				this.selectedList.length >= 1 &&
				this.selectedList.length < this.filteredSuggestionsList.length,
		};
	}

	get isSuggestionsListEmpty() {
		return this.suggestionsList.length === 0;
	}

	get modelName() {
		return this.model.constructor.modelName;
	}

	/**
	 * Determines if the "Show older Suggestions" button should be displayed.
	 * @returns {boolean} - True if the suggestions list length is greater than the
	 * maximum allowed suggestions, otherwise false.
	 */
	get canShowMoreSuggestionBtn() {
		return (
			this.suggestionsList.length > (this.maxSuggestions || MAX_SUGGESTIONS)
		);
	}

	/**
	 *
	 * Getter returns a subset of the suggestions list based on whether the
	 * "Show Older Suggestions" button has been clicked. If the button has been
	 * clicked, it returns the full suggestions list. Otherwise, it returns a
	 * limited subset of the suggestions list, up to the maximum number of
	 * suggestions allowed.
	 *
	 * @returns {Array} - The filtered suggestions list.
	 */
	get filteredSuggestionsList() {
		return this.isShowOlderSuggestionsClicked
			? this.suggestionsList.slice(0, this.maxSuggestions || MAX_SUGGESTIONS)
			: this.suggestionsList;
	}

	get currentItem() {
		return this.suggestionsList[this.currentPosition];
	}

	get linkedAssociationModules() {
		return Object.keys(LINKED_ASSOCIATIONS[this.moduleName]);
	}

	constructor() {
		super(...arguments);
		/*
		 * Assertions to ensure that the mandatory arguments `model` and `moduleName` are provided.
		 *
		 * The `model` argument is required for the component to function correctly. It represents the data model
		 * that the component will use to fetch and display suggestions. Without this argument, the component
		 * cannot operate as it won't have the necessary data context.
		 *
		 * The `moduleName` argument is required to determine the configuration for the suggestions. Each module
		 * may have different configurations for fetching and displaying suggestions.
		 */
		assert('model is a required argument', this.model);

		this.config = FREDDY_SUGGESTIONS_CONFIG_BY_MODULE[this.modelName];
	}

	/**
	 * Fetches similar suggestions and updates the suggestions list.
	 *
	 * @memberof ModuleFreddySuggestionsComponent
	 * @returns {Promise<void>}
	 */
	@task(function* () {
		let suggestions =
			yield this.similarSuggestions.getSimilarSuggestions.perform(
				[this.moduleName],
				this.config,
				this.model
			);
		if (suggestions[this.moduleName]) {
			this.summaryCarouselConfig = { ...SUMMARY_MODAL_CONFIG_BY_MODULE[this.moduleName]};
			this.fetchedSuggestionsIDs = this.config[this.moduleName].getIds(
				suggestions[this.moduleName]
			);
			if (this.fetchedSuggestionsIDs.length) {
				const response =
					yield this.similarSuggestions.getSuggestionsList.perform(
						this.moduleName,
						this.config,
						this.model,
						{ ids: this.fetchedSuggestionsIDs.join(), include: 'requester' }
					);
				this.store.pushPayload(this.moduleName, response);
				const associatedKey = this.config[this.modelName].associatedKey;
				const associatedIds = this.model[associatedKey];
				this.suggestionsList = this.store
				.peekAll(this.moduleName)
				.filter(suggestion => 
					this.fetchedSuggestionsIDs.includes(parseInt(suggestion.id)) &&
					!associatedIds.includes(parseInt(suggestion.id))
				);
			}
		}
	}).restartable() fetchFreddySuggestions;

	/**
	 * Added 'freddySuggestionSelected' property to toggle the selection state of all suggestions.
	 *
	 * If all suggestions are currently selected, it will deselect all of them.
	 * If not all suggestions are selected, it will select all of them.
	 */
	@action
	toggleAllSuggestions() {
		let isAllSelected = this.selectAllState.value;
		this.selectedList = A([]);

		this.filteredSuggestionsList.forEach((item) => {
			set(item, 'freddySuggestionSelected', !isAllSelected);
			if (!isAllSelected) {
				this.selectedList.pushObject(item);
			}
		});
	}

	/**
	 *
	 * @param {Number} position
	 * Will set the current position for the summary modal for the selected item
	 * and open the side modal for module summary.
	 */
	@action
	onSuggestionLinkClick(position) {
		this.currentPosition = position;
		this.showDetailsModal = true;
	}

	/**
	 * Added 'freddySuggestionSelected' to toggle the selection state of a single suggestion..
	 *
	 * If the suggestion is currently selected, it will deselect it.
	 * If the suggestion is not currently selected, it will select it.
	 *
	 * @param {Object} item - The suggestion item to toggle.
	 */
	@action
	toggleSuggestion(item) {
		if (item.freddySuggestionSelected) {
			this.selectedList.removeObject(item);
			set(item, 'freddySuggestionSelected', false);
		} else {
			this.selectedList.pushObject(item);
			set(item, 'freddySuggestionSelected', true);
		}
	}

	/**
	 * Action to show the remaining suggestions.
	 *
	 * This action sets the `isShowOlderSuggestionsClicked` property to `false`,
	 * indicating that the "Show Older Suggestions" button has been clicked and
	 * the remaining suggestions should be displayed.
	 */
	@action
	showRemainingSuggestions() {
		this.isShowOlderSuggestionsClicked = false;
	}

	/**
	 * Action to set the suggestions list based on the processedItemsData.
	 * It updates the suggestions list based on associate/di-associate suggestions and clears the processedItemsData.
	 */
	@action
	onProcessedItemsDataUpdate() {
		const { collection, associated } = this.args.processedItemsData;
		const filteredCollection = collection.filter((suggestion) =>
			this.fetchedSuggestionsIDs.includes(parseInt(suggestion.id))
		);
		if (filteredCollection.length) {
			if (associated) {
				this.suggestionsList = this.suggestionsList.filter(
					(suggestion) => !filteredCollection.includes(suggestion)
				);
			} else {
				this.suggestionsList = [...filteredCollection, ...this.suggestionsList];
			}
			this.suggestionsList.sort(
        (a, b) => this.fetchedSuggestionsIDs.indexOf(parseInt(a.id)) - this.fetchedSuggestionsIDs.indexOf(parseInt(b.id))
      );
			this.suggestionsList.forEach((item) => {
				set(item, 'freddySuggestionSelected', false);
			});
			this.args.clearProcessedItemsMap?.(this.moduleType);
		}
	}

	/**
	 * Will either show/hide the linked associations sidemodal and will set the current position if it passed.
	 * @param {Boolean} value 
	 * @param {Number} position 
	 */
	@action
	toggleAssociationsLink(value, position, linkedModule) {
		if(position !== undefined) {
			this.currentPosition = position;
		}
		if(linkedModule) {
			this.selectedLinkedAssociationTab = linkedModule;
		}
		this.showLinkedAssociations = value;
	}

	@action
	getLinkedModules(cardItem) {
		const moduleAssociationMap = LINKED_ASSOCIATIONS[this.moduleName];
		return this.linkedAssociationModules.reduce((associations, module) => {
			let count = cardItem[moduleAssociationMap[module]?.countKey];
			if(count) {
				associations.push({
					...moduleAssociationMap[module],
					count
				});
			}
			return associations;
		}, []);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		// Clean up the `selected` property on each item in the selected and suggestions list
		[...this.selectedList, ...this.suggestionsList].forEach((item) => {
			delete item.freddySuggestionSelected;
		});
	}
}
