import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, notifyPropertyChange } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { inject as service  } from '@ember/service';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import { TOASTR_TIMEOUT } from 'freshservice/constants/common/details/tabs/assets';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import { extractIdsFromAssociatedCisAndServicesIds } from 'freshservice/utils/d42-ci-helper';

const ExtendedCiInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(data) {
		// data is the ArrayProxy returned from query
		const totalPages = data?.meta?.total_pages || 0;
		this.canLoadMore = totalPages - 1 > this.currentPage;
	}
});

const ExtendedServiceInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(data) {
		// data is the ArrayProxy returned from query
		const totalPages = data?.meta?.total_pages || 0;
		this.canLoadMore = totalPages - 1 > this.currentPage;
	}
});

const ExtendedSoftwareInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(data) {
		// data is the ArrayProxy returned from query
		const totalPages = data?.meta?.total_pages || 0;
		this.canLoadMore = totalPages - 1 > this.currentPage;
	}
});

export default class EntityDetailsAssetsComponent extends Component {
    @service store;
    @service intl;
    @service fetch;
    @service currentAccount;
    @service currentUser;
    @service marketplaceAdapter;
    @service flashMessages;
    @service infinity;
    @service ciServicesInfinityStore;
    @service pubsub;

    @tracked toggleAssetModel = false;
    @tracked initialLoading = true;
    @tracked ciItemsInfinityModel = null;
    @tracked servicesInfinityModel = null;
    @tracked softwareInfinityModel = null;
    @tracked selectedNavTab = 'all';
    @tracked isLoadingMoreCis;
    @tracked isLoadingMoreServices;
    @tracked isLoadingMoreSoftware;
    @tracked canLoadMoreCisState;
    @tracked canLoadMoreServicesState;
    @tracked canLoadMoreSoftwareState;
    @tracked ciItemsCount;
    @tracked servicesCount;
    @tracked softwareCount;
    @tracked associatedCisAndServicesIds = {
        devices: [],
        assets: [],
        resources: [],
        services: []
    };

    updateTabCount = this.args.updateTabCount;

    get sectionsConfig() {
        return [
            {
                id: 'ci',
                countKey: 'ciItemsCount',
                dataKey: 'ciItems',
                loadTaskKey: 'loadCi',
                infinityModelKey: 'ciItemsInfinityModel',
                canLoadMoreStateKey: 'canLoadMoreCisState',
                href: '#ci-items--container',
                sectionSelector: '#ci-items--container',
                titleKey: 'fs.d42.associations-panel.nav-tabs.ci',
                isVisible: () => this.currentAccount.isHamEnabled
            },
            {
                id: 'services',
                countKey: 'servicesCount',
                dataKey: 'services',
                loadTaskKey: 'loadService',
                infinityModelKey: 'servicesInfinityModel',
                canLoadMoreStateKey: 'canLoadMoreServicesState',
                href: '#services--container',
                sectionSelector: '#services--container',
                titleKey: 'fs.d42.associations-panel.nav-tabs.services',
                isVisible: () => this.currentAccount.isHamEnabled
            },
            {
                id: 'software',
                countKey: 'softwareCount',
                dataKey: 'software',
                loadTaskKey: 'loadSoftware',
                infinityModelKey: 'softwareInfinityModel',
                canLoadMoreStateKey: 'canLoadMoreSoftwareState',
                href: '#software--container',
                sectionSelector: '#software--container',
                titleKey: 'fs.d42.associations-panel.nav-tabs.software',
                isVisible: () => this.currentAccount.isSamEnabled
            }
        ];
    }

    isSectionVisible(section) {
        return section.isVisible ? section.isVisible() : true;
    }

    get visibleSections() {
        return this.sectionsConfig.filter((section) => this.isSectionVisible(section));
    }

    resetSectionState(section) {
        this[section.infinityModelKey] = null;
        this[section.countKey] = 0;
        this[section.canLoadMoreStateKey] = false;
    }

    getSectionCount(section) {
        return this[section.countKey] || 0;
    }

    getSectionItems(section) {
        return this[section.dataKey] || A([]);
    }

    get totalVisibleSectionCount() {
        return this.visibleSections.reduce((total, section) => total + this.getSectionCount(section), 0);
    }

    constructor() {
        super(...arguments);
        this.isLoadingMoreCis = false;
        this.isLoadingMoreServices = false;
        this.isLoadingMoreSoftware = false;
        this.canLoadMoreCisState = false;
        this.canLoadMoreServicesState = false;
        this.canLoadMoreSoftwareState = false;
        this.ciItemsCount = 0;
        this.servicesCount = 0;
        this.softwareCount = 0;
        this.initializeAssociatedCisAndServicesIds();
        this.initalLoad.perform();

        this.pubsub.subscribe('ticketDetails-refreshInventoryAndServices--pubsubEvent', () => {
            this.initializeAssociatedCisAndServicesIds();
            this.initalLoad.perform();
        });
    }

    willDestroy() {
        this.pubsub.unsubscribe('ticketDetails-refreshInventoryAndServices--pubsubEvent');
        super.willDestroy();
    }

    @(task(function* () {
        try {
            // For new tickets (no parentModel.id), skip API calls and use associatedCisAndServicesIds
            if (this.isCreatePage) {
                this.initialLoading = false;
                return;
            }
            
            // For existing tickets, load from API
            const loadTasks = this.visibleSections.map((section) => this[section.loadTaskKey].perform());
            this.sectionsConfig
                .filter((section) => !this.isSectionVisible(section))
                .forEach((section) => this.resetSectionState(section));

            yield Promise.all(loadTasks);
            
            this.initialLoading = false;
            let countDiff = this.totalVisibleSectionCount - this.args.currentTab.count;
            this.updateTabCount(countDiff);
        } catch (er) {
            this.initialLoading = false;
            this.flashMessages.danger(this.intl.t('fs.d42.associate_ci.error'));
            console.error('Error loading CI, Service and Software data', er);
        }
    }).drop()) initalLoad;

    @(task(function* () {
        // Clear existing records for this type
        this.ciServicesInfinityStore.flushRecords('ci');
        
        const params = {
            perPage: 30,
            startingPage: 1,
            store: this.ciServicesInfinityStore,
            moduleName: this.moduleName,
            parentModelId: this.parentModel.id,
            associationType: 'cis'
        };

        this.ciItemsInfinityModel = yield this.infinity.model('ci', params, ExtendedCiInfinityModel);
        this.canLoadMoreCisState = this.ciItemsInfinityModel?.canLoadMore || false;
        this.ciItemsCount = this.ciItemsInfinityModel?.meta?.total_count || 0;
    }).drop()) loadCi;

    @(task(function* () {
        // Clear existing records for this type
        this.ciServicesInfinityStore.flushRecords('service');
        
        const params = {
            perPage: 30,
            startingPage: 1,
            store: this.ciServicesInfinityStore,
            moduleName: this.moduleName,
            parentModelId: this.parentModel.id,
            associationType: 'services'
        };

        this.servicesInfinityModel = yield this.infinity.model('service', params, ExtendedServiceInfinityModel);
        this.canLoadMoreServicesState = this.servicesInfinityModel?.canLoadMore || false;
        this.servicesCount = this.servicesInfinityModel?.meta?.total_count || 0;
    }).drop()) loadService;

    @(task(function* () {
        // Clear existing records for this type
        this.ciServicesInfinityStore.flushRecords('software');
        
        const params = {
            perPage: 30,
            startingPage: 1,
            store: this.ciServicesInfinityStore,
            moduleName: this.moduleName,
            parentModelId: this.parentModel.id,
            associationType: 'softwares'
        };

        this.softwareInfinityModel = yield this.infinity.model('software', params, ExtendedSoftwareInfinityModel);
        this.canLoadMoreSoftwareState = this.softwareInfinityModel?.canLoadMore || false;
        this.softwareCount = this.softwareInfinityModel?.meta?.total_count || 0;
    }).drop()) loadSoftware;

    @(task(function* () {
		/* The 'refresh impacted services' functionality is specific to the change module.
			As the backend provides a 202 no content response for this API, using it as a member action would result in an adapter error. 
			Therefore, we will utilize through fetch service. */
		yield this.fetch.request(`${pluralize(this.args.moduleName)}/${this.parentModel.id}/refresh-impacted-services`)
			.then(() => {
				this.flashMessages.success(this.intl.t('fs.services.refresh_impacted_services_msg'));
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}).drop()) refreshImpactServices;


    get showRefreshImpactedServices() {
		return this.moduleName === 'change' && this.canViewCmdb && this.args.permissions.impactedServices.edit;
	}

    get ciItems() {
        const ciSection = this.sectionsConfig.find((section) => section.id === 'ci');
        if (!this.isSectionVisible(ciSection)) {
            return A([]);
        }

        // For new tickets (no parentModel.id), use associatedCisAndServicesIds directly
        if (!this.parentModel?.id && this.associatedCisAndServicesIds) {
            const allCis = [
                ...(this.associatedCisAndServicesIds.devices || []),
                ...(this.associatedCisAndServicesIds.assets || []),
                ...(this.associatedCisAndServicesIds.resources || [])
            ];
            return A(allCis);
        }
        // For existing tickets, use infinity model
        return this.ciItemsInfinityModel || A([]);
    }

    get services() {
        const servicesSection = this.sectionsConfig.find((section) => section.id === 'services');
        if (!this.isSectionVisible(servicesSection)) {
            return A([]);
        }

        // For new tickets (no parentModel.id), use associatedCisAndServicesIds directly
        if (!this.parentModel?.id && this.associatedCisAndServicesIds) {
            const services = this.associatedCisAndServicesIds.services || [];
            return A(services);
        }
        // For existing tickets, use infinity model
        return this.servicesInfinityModel || A([]);
    }

    get software() {
        const softwareSection = this.sectionsConfig.find((section) => section.id === 'software');
        if (!this.isSectionVisible(softwareSection)) {
            return A([]);
        }
        return this.softwareInfinityModel || A([]);
    }

    get canLoadMoreCis() {
        // Use tracked state if available, otherwise fall back to infinity model
        return this.canLoadMoreCisState || this.ciItemsInfinityModel?.canLoadMore || false;
    }

    get canLoadMoreServices() {
        // Use tracked state if available, otherwise fall back to infinity model
        return this.canLoadMoreServicesState || this.servicesInfinityModel?.canLoadMore || false;
    }

    get canLoadMoreSoftware() {
        // Use tracked state if available, otherwise fall back to infinity model
        return this.canLoadMoreSoftwareState || this.softwareInfinityModel?.canLoadMore || false;
    }

    get canViewCmdb() {
        return this.currentAccount.isAssetManagementEnabled && this.currentUser.hasAbility('view_ci');
    }

    get canShowNavTabs() {
        const counts = this.visibleSections
            .map((section) => this.getSectionCount(section))
            .filter((count) => count > 0);
        return counts.length >= 2;
    }

    get totalAssociatedCount() {
        return this.ciItemsCount + this.servicesCount;
    }

    get navTabsConfig() {
        return [
            {
                id: 'all',
                label: this.intl.t('fs.d42.associations-panel.nav-tabs.all', {
                    count: this.totalVisibleSectionCount
                }),
                href: '#',
                isVisible: true
            },
            ...this.visibleSections.map((section) => ({
                id: section.id,
                label: this.intl.t(section.titleKey, {
                    count: this.getSectionCount(section)
                }),
                href: section.href,
                isVisible: this.getSectionCount(section) > 0
            }))
        ];
    }

    get showAssociateBtn() {
        return this.canViewCmdb
            && this.args.permissions.assets.edit
            && !this.marketplaceAdapter.interfaceFormProperties[this.moduleName]?.["associateAsset-hidden"]
            && !this.parentModel.archived;
    }

    get moduleName() {
        return this.args.moduleName
    }
    get parentModel() {
        return this.args.model || this.args.parentModel;
    }
    get isCreatePage() {
        return this.args.isCreatePage;
    }
    get isLoanerServiceRequest() {
        return this.parentModel.isLoanerServiceRequest;
    }
    get modalTitle() {
		return this.intl.t('fs.d42.associations-panel.modal_header');
	}
    get requesterAttrName() {
        return this.args.requesterAttrName || 'requester';
    }
    get requester() {
        return this.parentModel[this.requesterAttrName] ||
               (this.parentModel.requesterId ? this.store.peekRecord('user', this.parentModel.requesterId) : {});
    }

    get associatedCisAndServicesIdsForModal() {
        // Extract only IDs from associatedCisAndServicesIds for the modal
        // Modal expects: {devices: [id1, id2], assets: [id3], resources: [id4], services: [id5]}
        return extractIdsFromAssociatedCisAndServicesIds(this.associatedCisAndServicesIds);
    }
    get showEmptyState() {
        return this.visibleSections.every((section) => !this.getSectionItems(section).length);
    }

    get associatedCisAndServicesIdsFormParentModel() {
        return this.parentModel?.associatedCisAndServicesIds || {};
    }

    @action
    initializeAssociatedCisAndServicesIds() {
        if (!this.parentModel) {
            return;
        }
        const associatedD42Entities = this.associatedCisAndServicesIdsFormParentModel;
        const keys = ['devices', 'assets', 'resources', 'services', 'software'];
        this.associatedCisAndServicesIds = {};
        
        keys.forEach(key => {
            let apiKey = key === 'services' ? 'business_services' : key ;
            this.associatedCisAndServicesIds[key] = Array.isArray(associatedD42Entities[apiKey]) 
                ? [...associatedD42Entities[apiKey]] 
                : [];
        });

        const ciCount = (this.associatedCisAndServicesIds.devices?.length || 0) +
            (this.associatedCisAndServicesIds.assets?.length || 0) +
            (this.associatedCisAndServicesIds.resources?.length || 0);
        const serviceCount = this.associatedCisAndServicesIds.services?.length || 0;
        this.ciItemsCount = ciCount;
        this.servicesCount = serviceCount;
    }

    // Map payload keys to local instance keys
    // Payload formats:
    // - associateCi: { device_ids, asset_ids, resource_ids, businessapp_ids }
    // - replaceAsset: { item_id } or { item_ids }
    // Local instance uses: devices, assets, resources, services
    updateLocalAssociatedCisAndServicesIds(payload) {
        // Handle replaceAsset format: { item_id: deviceId }
        if (payload.item_id) {
            const existingIds = this.associatedCisAndServicesIds['devices'] || [];
            this.associatedCisAndServicesIds['devices'] = [
                ...new Set([...existingIds, payload.item_id])
            ];
            notifyPropertyChange(this, 'associatedCisAndServicesIds');
            return;
        }
        
        // Handle replaceAsset format: { item_ids: [...] }
        if (payload.item_ids && Array.isArray(payload.item_ids)) {
            const existingIds = this.associatedCisAndServicesIds['devices'] || [];
            this.associatedCisAndServicesIds['devices'] = [
                ...new Set([...existingIds, ...payload.item_ids])
            ];
            notifyPropertyChange(this, 'associatedCisAndServicesIds');
            return;
        }
        
        // Handle associateCi format: { device_ids, asset_ids, resource_ids, businessapp_ids }
        const payloadToLocalKeyMap = {
            'device_ids': 'devices',
            'asset_ids': 'assets',
            'resource_ids': 'resources',
            'businessapp_ids': 'services',
            'software_ids': 'software'
        };

        Object.keys(payload).forEach(payloadKey => {
            const localKey = payloadToLocalKeyMap[payloadKey];
            if (localKey && Array.isArray(payload[payloadKey])) {
                // Merge new IDs with existing ones, avoiding duplicates
                const existingIds = this.associatedCisAndServicesIds[localKey] || [];
                const newIds = payload[payloadKey];
                this.associatedCisAndServicesIds[localKey] = [
                    ...new Set([...existingIds, ...newIds])
                ];
            }
        });
        notifyPropertyChange(this, 'associatedCisAndServicesIds');
    }

    removeFromAssociatedCisAndServicesIds(assetItem, assetType) {
        const itemId = assetItem?.item_id || assetItem?.id || assetItem;
        if (!itemId) return;

        let targetKey;

        if (assetType === 'service') {
            targetKey = 'services';
        } else if (assetType === 'software') {
            targetKey = 'software';
        } else if (assetType === 'ci') {
            switch(assetItem.category) {
                case 'Device':
                    targetKey = 'devices';
                    break;
                case 'Asset':
                    targetKey = 'assets';
                    break;
                default:
                    targetKey = 'resources';
                    break;
            }
        }

        if (targetKey) {
            const targetArray = this.associatedCisAndServicesIds[targetKey] || [];
            this.associatedCisAndServicesIds = {
                ...this.associatedCisAndServicesIds,
            }
            this.associatedCisAndServicesIds[targetKey] = targetArray.filter(item => {
                const currentItemId = item?.item_id || item?.id || item;
                return currentItemId !== itemId;
            });
        }
    }

    @action
    onNavTabClick(navId, event) {
        event.preventDefault();

        const validTabs = this.visibleSections.map((section) => section.id);

        if (validTabs.includes(navId)) {
            this.selectedNavTab = navId;
        } else {
            this.selectedNavTab = 'all';
        }

        this.sectionsConfig.forEach((section) => {
            const element = document.querySelector(section.sectionSelector);
            if (!element) {
                return;
            }

            if (this.selectedNavTab === 'all') {
                if (this.isSectionVisible(section)) {
                    element.show();
                } else {
                    element.hide();
                }
                return;
            }

            if (this.selectedNavTab === section.id) {
                element.show();
            } else {
                element.hide();
            }
        });
    }
    @action
    openAssetModal() {
        this.toggleAssetModel = !this.toggleAssetModel;
    }
    @action
    onCIAssociate(payload, count, entityType) {
        // Use replaceAsset API for D42 loaner service requests, otherwise use associateCi
        const apiCall = (this.currentAccount.isD42Enabled && this.isLoanerServiceRequest)
            ? this.parentModel.replaceAsset(payload)
            : this.parentModel.associateCi(payload);
        
        apiCall.then(() => {
            this.toggleAssetModel = false;
            let flashMessageKey = 'fs.d42.associations-panel.associated_successfully'
            if(entityType === 'services') {
                flashMessageKey += `.service.${count > 1 ? 'other' : 'one'}`;
            } else {
                flashMessageKey += '.ci';
            }

            this.flashMessages.success(this.intl.t(flashMessageKey));
            this.initialLoading = true;
            // Reload all infinity models (including software to ensure sync)
            Promise.all(this.visibleSections.map((section) => this[section.loadTaskKey].perform())).then(() => {
                this.initialLoading = false;
                // Reset tracked counts from meta after reload
                this.ciItemsCount = this.ciItemsInfinityModel?.meta?.total_count || 0;
                this.servicesCount = this.servicesInfinityModel?.meta?.total_count || 0;
                this.softwareCount = this.softwareInfinityModel?.meta?.total_count || 0;
                let countDiff = this.totalVisibleSectionCount - this.args.currentTab.count;
                this.updateTabCount(countDiff);
            }).catch(() => {
                this.initialLoading = false;
            });
            this.updateLocalAssociatedCisAndServicesIds(payload);
        }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        })
    }
    @action
	closeAssetModal() {
		this.toggleAssetModel = false;
	}
    @action
    async loadMoreCi(infinityModel) {
        if (infinityModel?.canLoadMore && !this.isLoadingMoreCis) {
            this.isLoadingMoreCis = true;
            try {
                await this.infinity.infinityLoad(infinityModel);
                // Update tracked state after loading more
                this.canLoadMoreCisState = infinityModel?.canLoadMore || false;
            } catch (error) {
                console.error('Error loading more CI data:', error);
                this.flashMessages.danger(this.intl.t('fs.d42.associate_ci.error'));
            } finally {
                this.isLoadingMoreCis = false;
            }
        }
    }

    @action
    async loadMoreService(infinityModel) {
        if (infinityModel?.canLoadMore && !this.isLoadingMoreServices) {
            this.isLoadingMoreServices = true;
            try {
                await this.infinity.infinityLoad(infinityModel);
                // Update tracked state after loading more
                this.canLoadMoreServicesState = infinityModel?.canLoadMore || false;
            } catch (error) {
                console.error('Error loading more Service data:', error);
                this.flashMessages.danger(this.intl.t('fs.d42.associate_ci.error'));
            } finally {
                this.isLoadingMoreServices = false;
            }
        }
    }

    @action
    async loadMoreSoftware(infinityModel) {
        if (infinityModel?.canLoadMore && !this.isLoadingMoreSoftware) {
            this.isLoadingMoreSoftware = true;
            try {
                await this.infinity.infinityLoad(infinityModel);
                // Update tracked state after loading more
                this.canLoadMoreSoftwareState = infinityModel?.canLoadMore || false;
            } catch (error) {
                console.error('Error loading more Software data:', error);
                this.flashMessages.danger(this.intl.t('fs.d42.associate_ci.error'));
            } finally {
                this.isLoadingMoreSoftware = false;
            }
        }
    }

    switchToAllTab() {
        this.selectedNavTab = 'all';
        this.sectionsConfig.forEach((section) => {
            const element = document.querySelector(section.sectionSelector);
            if (!element) {
                return;
            }

            if (this.isSectionVisible(section)) {
                element.show();
            } else {
                element.hide();
            }
        });
    }

    @action
    onRemoveAsset(assetItem, assetType) {
        // For new tickets (create page), don't make API call - just remove from temporary storage
        if (this.isCreatePage) {
            // Remove from temporary storage (associatedCisAndServicesIds)
            this.removeFromAssociatedCisAndServicesIds(assetItem, assetType);
            
            // Call parent's onRemoveAsset callback to update associatedAssets array
            // This ensures the "+ Associate" button reappears when all items are removed
            if (this.args.onRemoveAsset) {
                this.args.onRemoveAsset(assetItem, assetType);
            }
            
            // Update counts
            if(assetType === 'ci') {
                if (this.ciItemsCount > 0) {
                    this.ciItemsCount--;
                }
                // If we're on 'ci' tab and this was the last CI, switch to 'all' tab
                if (this.selectedNavTab === 'ci' && this.ciItemsCount === 0) {
                    this.switchToAllTab();
                }
            } else {
                if (this.servicesCount > 0) {
                    this.servicesCount--;
                }                
                // If we're on 'services' tab and this was the last service, switch to 'all' tab
                if (this.selectedNavTab === 'services' && this.servicesCount === 0) {
                    this.switchToAllTab();
                }
            }
            
            let flashMessageKey = `fs.d42.associations-panel.disassociated_successfully.${assetType}`;
            this.flashMessages.success(this.intl.t(flashMessageKey), { timeout: TOASTR_TIMEOUT });
            return;
        }

        this.parentModel.disassociate({
            itam_cmdb_request_id : parseInt(assetItem.itam_cmdb_request_id)
        })
        .then(() => {
            if(assetType === 'ci') {
                // Remove from infinity model
                if (this.ciItemsInfinityModel) {
                    this.infinity.replace(this.ciItemsInfinityModel, this.ciItemsInfinityModel.without(assetItem));
                    // Decrement total count in meta
                    if (this.ciItemsInfinityModel.meta && this.ciItemsInfinityModel.meta.total_count > 0) {
                        this.ciItemsInfinityModel.meta.total_count--;
                    }
                    // Update tracked count
                    if (this.ciItemsCount > 0) {
                        this.ciItemsCount--;
                    }
                }
                this.updateTabCount(-1);
                
                // If we're on 'ci' tab and this was the last CI, switch to 'all' tab
                if (this.selectedNavTab === 'ci' && this.ciItemsCount === 0) {
                    this.switchToAllTab();
                }
            } else if (assetType === 'service') {
                // Remove from infinity model
                if (this.servicesInfinityModel) {
                    this.infinity.replace(this.servicesInfinityModel, this.servicesInfinityModel.without(assetItem));
                    // Decrement total count in meta
                    if (this.servicesInfinityModel.meta && this.servicesInfinityModel.meta.total_count > 0) {
                        this.servicesInfinityModel.meta.total_count--;
                    }
                    // Update tracked count
                    if (this.servicesCount > 0) {
                        this.servicesCount--;
                    }
                }
                this.updateTabCount(-1);
                
                // If we're on 'services' tab and this was the last service, switch to 'all' tab
                if (this.selectedNavTab === 'services' && this.servicesCount === 0) {
                    this.switchToAllTab();
                }
            } else if (assetType === 'software') {
                // Remove from infinity model
                if (this.softwareInfinityModel) {
                    this.infinity.replace(this.softwareInfinityModel, this.softwareInfinityModel.without(assetItem));
                    // Decrement total count in meta
                    if (this.softwareInfinityModel.meta && this.softwareInfinityModel.meta.total_count > 0) {
                        this.softwareInfinityModel.meta.total_count--;
                    }
                    // Update tracked count
                    if (this.softwareCount > 0) {
                        this.softwareCount--;
                    }
                }
                this.updateTabCount(-1);
                
                // If we're on 'software' tab and this was the last software, switch to 'all' tab
                if (this.selectedNavTab === 'software' && this.softwareCount === 0) {
                    this.switchToAllTab();
                }
            }
            
            // Remove the ID from associatedCisAndServicesIds
            this.removeFromAssociatedCisAndServicesIds(assetItem, assetType);
            
            let flashMessageKey = `fs.d42.associations-panel.disassociated_successfully.${assetType}`;
            this.flashMessages.success(this.intl.t(flashMessageKey), { timeout: TOASTR_TIMEOUT });
        })
        .catch(() => {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
        })
    }
}