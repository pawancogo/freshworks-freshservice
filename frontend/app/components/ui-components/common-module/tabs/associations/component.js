import Component from '@glimmer/component';

import { action } from '@ember/object';
import { underscore } from '@ember/string';
import { pluralize } from 'ember-inflector';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';

const MKP_ASSOCIATION_EVENTS = ['change', 'problem', 'change_cause'];
const ASSOCIATIONS_TAB_NAME= 'associations';
const FREDDY_SUGGESTIONS_AVAILABLE_MODULES = ['ticket'];

export default class AssociationsComponent extends Component {
	@service fetch;
	@service store;
	@service intl;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service marketplaceAdapter;
	@service entityAssociations;
	@service('project') projectService;

	@tracked modelCollections = {};
	@tracked projectTaskModelCollection;
	@tracked projectModelCollection;
	@tracked cardVoidValues = [];

	@tracked isAssociationEmpty = false;
	@tracked hasCardLoaded = false;
	@tracked hasLoadMore = [];
	@tracked processedItemsMap = {};

	constructor() {
		super(...arguments);

		// for quick actions
		if(this.args.additionalOps?.updateAssociationDependencies) {
			this.args.additionalOps?.updateAssociationDependencies?.({
				callbacks: {
					projectCardListUpdate: this.projectCardListUpdate,
					linkAssociateItem: this.linkAssociateItem
				}
			});
		}
	}

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

	get canShowDropdown() {
		return this.config.showDropdown && (!this.isAssociationEmpty || this.hasLoadMore.length) && this.hasCardLoaded;
	}

	get canShowEmptyState() {
		return !this.hasLoadMore.length && this.isAssociationEmpty && this.hasCardLoaded;
	}

	get config() {
		// when this component is used directly
		return {
			...this.args.additionalOps,
			projectCardListUpdate: this.projectCardListUpdate,
			linkAssociateItem: this.linkAssociateItem
		};
	}

	get isNewGenPm() {
		return (this.currentAccount.hasFeature('fr_project') && this.currentAccount.installedApps.freshrelease) || this.projectService.isFrV2IntegrationEnabled;
	}

	/**
		 * TotalCard Section Count
		 * It is used to count the number sections/modules.
		 * Based on the isFreshidV2Account, the project modules will be displayed.
		 * So the total of two section (project, project task) are added to
		 * defaultCardCount values.
		 *
	* */
	get totalCardCount() {
		let defaultCardCount = this.config.cardCount; // default - possible cards count

		if (this.args.restrictBusinessAgentAccess) {
			defaultCardCount = 0;
		}
		if (this.isNewGenPm) {
			return defaultCardCount + 2;
		}
		return defaultCardCount;
	}

	get canShowFreddySuggestions() {
		return FREDDY_SUGGESTIONS_AVAILABLE_MODULES.includes(this.args.moduleName);
	}

	onDetachSuccess(subModuleName, subModuleType, subModuleModel, collection) {
		collection.removeObject(subModuleModel);

		let keyName = subModuleType ? subModuleType : subModuleName;
		if (!this.modelCollections?.[underscore(keyName)]?.length) {
			this.cardVoidValues.forEach((data) => {
				if (Object.prototype.hasOwnProperty.call(data, underscore(keyName))) {
					data[underscore(keyName)] = true
				}
			});
			this.isCardVoid();

			if (keyName !== 'purchase-order') {
				this.config?.detachAssociatedModules(keyName);
			}
		}

		// on detach update service
		this.entityAssociations[`${this.args.moduleName}AssociatedList`] = this.modelCollections;
		// The updateTabCount is used to mutate the meta info from the tab area
		this.tabCountUpdate(-1);
	}
  

	/**
	 * When a module (TCPR) item is associated/de-associated from associations
	 * Add/Remove the properties to the processedItemsMap property.
	 *
	 * @param {string} subModuleType - The type of the sub-module.
	 * @param {Array} collection - The collection of associated items.
	 * @param {boolean} associated - The association status of the item.
	 */
	setProcessedItemsMap(subModuleType, collection, associated) {
		this.processedItemsMap = {
			[subModuleType]: {
				collection,
				associated,
			},
		};
	}

	@action
	updateHasLoadMore(moduleName, hasLoadMore) {
		if(hasLoadMore && !this.hasLoadMore.includes(moduleName)) {
			this.hasLoadMore.push(moduleName);
		} else if(!hasLoadMore) {
			this.hasLoadMore = this.hasLoadMore.filter(x => x !== moduleName);
		}
	}

	@action
	associationCollection(subModuleName, subModuleType, collection) {
		let type = subModuleType ? subModuleType : subModuleName;
		this.modelCollections[`${underscore(type)}`] = collection;
		// on load update service
		this.entityAssociations[`${this.args.moduleName}AssociatedList`] = this.modelCollections;
	}

	// cardVoid is used to validate the card modal empty state scenario
	@action
	isCardVoid(subModuleName, subModuleType, value) {
		let keyName = subModuleType ? subModuleType : subModuleName;

		if (subModuleName) {
			let emptyHash = {};
			emptyHash[underscore(keyName)] = value;
			this.cardVoidValues.push(emptyHash);
		}

		if (!value && value !== undefined) {
			this.config?.associatedModules(keyName);
		}

		let emptyStateValues = [];

		if (this.cardVoidValues.length) {
			this.cardVoidValues.forEach((emptyState) => {
				emptyStateValues.push(Object.values(emptyState));
				this.isAssociationEmpty = !emptyStateValues.flat().includes(false);
			});
		}

		if ((this.cardVoidValues.length === this.totalCardCount) && !this.hasCardLoaded) {
			this.hasCardLoaded = true;
		}
	}

	@action
	updateProjectEmptyScenario(subModuleName, isCollectionEmpty) {
		this.cardVoidValues.forEach((data) => {
			if (Object.prototype.hasOwnProperty.call(data, underscore(subModuleName))) {
				data[underscore(subModuleName)] = isCollectionEmpty;
			}
		});

		this.isCardVoid();
	}

	@action
	projectCardListUpdate(newItem, subModuleName) {
		if (subModuleName === 'project') {
			this.projectModelCollection.unshiftObject(newItem);
		} else {
			this.projectTaskModelCollection.unshiftObject(newItem);
		}

		this.updateProjectEmptyScenario(subModuleName, false);
		this.tabCountUpdate(1);
	}

	@action
	projectTaskInstance(instance) {
		this.projectTaskModelCollection = instance.lastSuccessful.value;
	}

	@action
	projectInstance(instance) {
		this.projectModelCollection = instance.lastSuccessful.value;
	}

	@action
	detachAssociatedItem(subModuleModel, collection, config) {
		let dissociateConfig = config?.dissociateConfig || {};

		let parentId = this.args.parentModel.id;
		let body = { type: 'unlink', ...dissociateConfig?.body };

		let url = dissociateConfig?.url?.(subModuleModel) || `${pluralize(this.args.moduleName)}/${parentId}/${pluralize(config.subModuleName)}/${subModuleModel.id}`;

		this.fetch.request(url, { method: dissociateConfig?.method || 'PUT', body }).then(() => {
			// focus to detach button on removal of current item
			let currentIndex = collection.indexOf(subModuleModel);
			let nextIndex = collection[currentIndex + 1] || collection[currentIndex - 1];
			document.getElementById(`detach-btn-${nextIndex?.id}`)?.focus();
			if(!nextIndex) {
				document.querySelector('.association-wrapper .association-dropdown .ember-basic-dropdown-trigger')?.focus();
			}

			this.onDetachSuccess(config.subModuleName, config.subModuleType, subModuleModel, collection);

			if(config?.canLinkSubModuleToModel) {
				this.args.parentModel[config.subModuleName] = null;
			}
				this.setProcessedItemsMap(config.subModuleType, [subModuleModel], false);
				this.flashMessages.success(
					this.intl.t(
						`fs.common.modules.associations.${config.subModuleName}_dissociated`
					)
				);
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}

	@action
	updateModelCollection(subModuleName) {
		if (this.modelCollections?.[subModuleName]?.length) {
			this.cardVoidValues.forEach((data) => {
				if (Object.prototype.hasOwnProperty.call(data, subModuleName)) {
					data[subModuleName] = false;
				}
			});

			this.isCardVoid();

			if (subModuleName !== 'purchase_order') {
				this.config?.associatedModules(subModuleName);
			}
		}
	}

	@action
	linkAssociateItem(subModuleName, item, config) {
		if (config?.multiple) {
			let collection = this.modelCollections[subModuleName];
			this.setProcessedItemsMap(subModuleName, item, true);
			if (Array.isArray(item)) {
				item.length > 1
					? collection.unshiftObjects(item)
					: collection.unshiftObject(item[0]);
			} else {
				collection.unshiftObject(item);
			}
		} else {
			this.modelCollections[subModuleName].pushObject(item);
		}

		this.updateModelCollection(subModuleName);
		this.tabCountUpdate(item?.length || 1);
		// on attach update service
		this.entityAssociations[`${this.args.moduleName}AssociatedList`] = this.modelCollections;
		this.showModal = false;

		if(this.args.moduleName === 'ticket' && MKP_ASSOCIATION_EVENTS.includes(subModuleName)){
			this.marketplaceAdapter.publishEvent({ 
				type: MarketplaceConstants.eventMap[this.args.page][config.eventType]
			});
		}
	}

	@action
	tabCountUpdate(value) {
		this.args.updateTabCount(value, ASSOCIATIONS_TAB_NAME);
	}
  

	/**
	 * Remove the processedItemsMap properties after performing actions (associate/de-associate).
	 *
	 * @param {Object} processedItemsMap
	 */
	@action
	clearProcessedItemsMap(moduleType) {
		this.processedItemsMap[moduleType] = {}
	}
}
