import Component from '@glimmer/component';
import { inject as service  } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { TOASTR_TIMEOUT, CMDB_REQUEST_ID_KEY_BY_MODULE } from 'freshservice/constants/common/details/tabs/assets';
import { MarketplaceConstants, isMkpSupported } from 'freshservice/constants/marketplace-util';
import { run } from '@ember/runloop';
import { scrollFieldToFocus } from 'freshservice/utils/common';

const DEBOUNCE_DELAY = 500;
export default class EntityDetailsAssetsComponent extends Component {
    @service currentAccount;
    @service currentUser;
    @service store;
    @service flashMessages;
    @service intl;
    @service fetch;
    @service marketplaceAdapter;
    @tracked linkedAsset;
    @tracked loanerAssetTypeId;
    @tracked toggleAssetModel = false;
    @tracked brAssetState = this.parentModel.brFieldStates?.config_item_ids || {};

    updateTabCount = this.args.updateTabCount;
    componentElem;

    get parentModel() {
        return this.args.model || this.args.parentModel;
    }

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

    get moduleName() {
        return this.args.moduleName
    }

    get canViewCmdb() {
        return this.currentAccount.isAssetManagementEnabled && this.currentUser.hasAbility('view_ci');
    }

    get showAssociateBtn() {
        return this.canViewCmdb
            && this.args.permissions.assets.edit
            && !this.marketplaceAdapter.interfaceFormProperties[this.moduleName]?.["associateAsset-hidden"]
            && !this.parentModel.archived;
    }

    get isLoanerServiceRequest() {
        return this.parentModel.isLoanerServiceRequest;
    }

    get linkedAssets() {
        return this.parentModel.associatedAssets;
    }

    get hasLinkedAssets() {
        return this.linkedAssets.length;
    }

    get canReplaceAsset() {
		return this.isLoanerServiceRequest && this.hasLinkedAssets;
	}

    get modalTitle() {
		return this.canReplaceAsset ? this.intl.t('fs.tickets.assets.replace_asset') : this.intl.t('fs.assets.associate_assets.title');
	}

    get associateCiButtonText(){
        if (this.isLoanerServiceRequest){
            return this.intl.t('fs.tickets.assets.replace_asset');
        } else if (this.currentAccount.hasTempFeature('itam_powered_from_device42')) {
            return this.intl.t('fs.form.button.associate');
        } else {
            return this.intl.t('fs.assets.associate_assets.title');
        }
    }

    // TODO: temp fix for requester async true model issue, using another attr in problem for now, will be fix and removed once async set false in model
    get requesterAttrName() {
        return this.args.requesterAttrName || 'requester';
    }

    get requester() {
        return this.parentModel[this.requesterAttrName] ||
               (this.parentModel.requesterId ? this.store.peekRecord('user', this.parentModel.requesterId) : {});
    }

    // Requester's asset option should not be shown for deactivated/forgotten user
    get canShowRequesterAssetOption() {
		return this.requester && !this.requester.deleted && !this.requester.forgotten && !this.requester.isSystem;
	}

    get assetOptionIdToSelect() {
        return this.isLoanerServiceRequest ? this.loanerAssetTypeId
                : (this.canShowRequesterAssetOption ? this.requester.id : "all");
    }

    get assetListFilterParams() {
        const moduleName = this.moduleName
        let filterType = this.isLoanerServiceRequest ? 'loaner_filter' : `${moduleName}_filter`;
        return `filter_type=${filterType}&${moduleName}_id=${this.parentModel.id}`;
    }

    get requesterFilterOptions() {
        if (this.canShowRequesterAssetOption) {
            return {
                id: this.requester.id,
                label: this.intl.t('fs.tickets.assets.requester_assets', {requester: this.requester.name}),
                value: "requester_id"
            };
        }
        return null;
    }

    constructor() {
        super(...arguments);
        this.loadLinkedAssets.perform();
    }

	@action
	onInit(elem) {
		this.componentElem = elem;
        this.toggleFocusListener();
	}

    @(task(function * () {
        let response = yield this.parentModel.fetchAssociatedAssets();
        this.store.pushPayload({'associated-assets': response.associated_assets});

        // To filter asset type for loaner SR
        if(this.isLoanerServiceRequest) {
            this.loanerAssetTypeId = response.meta?.ci_type_id;
        }
    }).drop()) loadLinkedAssets;

    @(task(function* (assetToReplace) {
		yield this.parentModel.replaceAsset({"item_id": parseInt(assetToReplace)})
			.then((data) => {
				this.store.unloadAll('associated-asset');
				this.assetAssociateSuccessCB(data.associated_assets, "replace");
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}).drop()) replaceAsset;

	@(task(function* (assetsToAssociate) {
		yield this.parentModel.associateAssets({"item_ids": assetsToAssociate})
			.then((data) => {
				this.assetAssociateSuccessCB(data.associated_assets, "associate", assetsToAssociate.length);
                if (data.meta) {
                    //if we associate assets, each asset have a impact, it will affect the parent entity impact & urgency
                    this.store.pushPayload({
                        [`${this.moduleName}s`]: {
                            id: this.parentModel.id,
                            impact: data.meta.impact,
                            urgency: data.meta.urgency
                        },
                    });
                }
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}).drop()) associateAsset;

    @action
    applyBRState() {
        this.brAssetState = this.parentModel.brFieldStates?.config_item_ids || {};
    }

	@action
	closeAssetModal() {
		this.toggleAssetModel = false;
        this.focusAssociatedAssetsBtn();
	}

    @action
    openAssetModal() {
        this.toggleAssetModel = !this.toggleAssetModel;
    }

    @action
    removeAsset(linkedAsset) {
        if(linkedAsset) this.linkedAsset = linkedAsset;
        let isSoftwareAsset = this.linkedAsset.assetType === 'cmdb_application';
        let promise;
        const linkedAssetIndex = this.linkedAssets.indexOf(this.linkedAsset);
        if (isSoftwareAsset) {
            promise = this.detachFulfilledAsset(this.linkedAsset);
        }
        else {
            promise = this.detachLinkedAsset(this.linkedAsset);
        }

        promise.then(() => {
            const prevIndex = linkedAssetIndex - 1;
            if (this.linkedAssets.length > 0 && linkedAssetIndex === 0) {
                this.handleDetachFocus(this.linkedAssets.objectAt(linkedAssetIndex)?.id);
            } else if (prevIndex >= 0) {
                this.handleDetachFocus(this.linkedAssets.objectAt(prevIndex)?.id);
            } else {
                run.next(() => this.focusAssociatedAssetsBtn());
            }
        })
    }

    @action
    onRemoveAssetModalClose() {
        const linkedAssetIndex = this.linkedAssets.indexOf(this.linkedAsset);
        this.handleDetachFocus(this.linkedAssets.objectAt(linkedAssetIndex)?.id);
    }

    @action
    removeAssetConfirmation(linkedAsset) {
        this.linkedAsset = linkedAsset;
    }

    @action
    onAssetAssociate(assetsToAssociate) {
        let assetsIdArray = assetsToAssociate.map((asset) => {return asset.id})
        let promise;
        if (this.canReplaceAsset) {
            promise = this.replaceAsset.perform(assetsIdArray[0]);
        }
        else {
            promise = this.associateAsset.perform(assetsIdArray);
        }
        promise.then(() => this.focusAssociatedAssetsBtn());
    }

    detachLinkedAsset() {
        return this.parentModel.detachAsset({
            [CMDB_REQUEST_ID_KEY_BY_MODULE[this.moduleName]] : parseInt(this.linkedAsset.id)
        })
        .then(() => this.detachAssetSuccesCB(this.linkedAsset))
        .catch(() => this.detachAssetFailureCB());
    }

    detachFulfilledAsset() {
        let options = {
			method: 'DELETE',
		};
        let detachURL = `fulfill_service_request/${this.linkedAsset.id}`;
        return this.fetch.request(detachURL, options)
        .then(() => this.detachAssetSuccesCB(this.linkedAsset))
        .catch(() => this.detachAssetFailureCB());
    }

    async detachAssetSuccesCB(linkedAsset) {
        let assetObj = this.store.peekRecord('associated-asset', linkedAsset.id);
        document.querySelector(`#associated-asset-${linkedAsset.id}`).classList.add('transform-delete');
		await timeout(DEBOUNCE_DELAY);
        assetObj.unloadRecord();
        this.updateTabCount(-1);
        this.flashMessages.success(this.intl.t('fs.tickets.assets.asset_removed_successfully'), { timeout: TOASTR_TIMEOUT });
    }

    detachAssetFailureCB() {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
    }

    assetAssociateSuccessCB(associatedAssets, actionType, updatedCount) {
        associatedAssets.forEach(asset => {
            this.store.pushPayload({'associated-assets': asset});
        });
        this.toggleAssetModel = false;
        if (actionType === "associate") {
            this.updateTabCount(updatedCount);
        }
        if (isMkpSupported(this.moduleName && this.args.page)) {
					let eventType = MarketplaceConstants.eventMap[this.args.page]['assetAssociated'];
          eventType && this.marketplaceAdapter.publishEvent({ type: eventType});
        }
        this.flashMessages.success(this.intl.t('fs.tickets.assets.asset_associated_successfully'));
    }

    handleDetachFocus(id) {
        let prefix = `#associated-asset-${id}`;

        const detachBtn = this.componentElem.querySelector(`${prefix} .asset-list-icons.remove-asset`);
        detachBtn && detachBtn.focus({focusVisible: true});
    }

    focusAssociatedAssetsBtn() {
        const addBtn = this.componentElem.querySelector('[data-id="associate-assets-btn"]');
        addBtn && addBtn.focus({focusVisible: true});
    }

    toggleFocusListener(remove) {
        const eventName = `${remove ? 'remove' : 'add'}EventListener`;
        this.componentElem?.[eventName]('focus', this.scrollFieldToFocus, true);
    }

    @action
    scrollFieldToFocus(evt) {
        let isKeyboardUser = document.body.classList.contains('keyboard-user');
        if (isKeyboardUser) {
            const height = getElemHeight('#header-top-bar')
            + getElemHeight(`.${this.args.moduleName}-show-page .sticky-element--sticky-top`)

           scrollFieldToFocus(evt.target, height, 0);
        }

        function getElemHeight(elemId) {
          return document.querySelector(elemId)?.getBoundingClientRect?.()?.height || 0;
        }
    }

    willDestroy() {
        super.willDestroy(...arguments);
        this.toggleFocusListener(true);
    }
}
