import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { TCPR_PRIORITY_MAPPING } from 'freshservice/constants/property';
import { TAKE_ACTION_ERROR_TYPES } from 'freshservice/constants/assets/cloud-assets-list-view';

export default class CloudTakeActionComponent extends Component {
    @service intl;
    @service fetch;
    @service flashMessages;
    @service store;
    @service currentAccount;

    @tracked catalogItem;
    @tracked isSummaryPageVisible = false;
    @tracked serviceReq;
    @tracked actionTypes = [];
    @tracked errorType;
    @tracked errorMessage;
    @tracked defaultData = [];
    actionTypeModel = {
        selectedActionType: null
    }

    get priority() {
        return {
            name: this.serviceReq?.priority.name,
            label: this.intl.t('fs.common.priority'),
            className: TCPR_PRIORITY_MAPPING[this.serviceReq?.priority.id]?.class
        }
    }
    
    get hasPermissionError() {
        return this.errorType === TAKE_ACTION_ERROR_TYPES.PERMISSION;
    }

    constructor() {
        super(...arguments);
        this.fetchAssetAssociatedCatalog.perform();
    }

    @(task(function* () {
        const catalogConfig = yield this.fetch.request(`cloud-assets/catalog-item?config_item_id=${this.args.assetId}&app_id=${this.args.appId}`).catch(err => {
            this.errorMessage = err.errors?.[0].message || this.intl.t('fs.assets.take_action.catalogs_removed');
        });
        if(catalogConfig)
            this.actionTypes = catalogConfig.catalog_items.map(item => ({id: item.catalog_display_id, label: item.action_name}));
	}).restartable()) fetchAssetAssociatedCatalog;

    @(task(function* (selectedActionType) {
        const assetId = this.args.assetId;
        this.catalogItem = null;
        this.errorType = null;
        yield this.store.findRecord('service-item', selectedActionType, {reload: true})
            .then(item => {
                const assetField = item.customFields.find(f => f.formserv_field_name === `cf_asset_${this.currentAccount.id}`),
                    selectedAsset = {
                        id: assetId,
                        value: this.args.assetName
                    };
                if(assetField) {
                    this.defaultData = [{
                        key: `sr_${assetField.name}`,
                        value: selectedAsset
                    }];
                    assetField.editable = false;
                }
                this.catalogItem = item;
                this.errorType = null
            })
            .catch(err => this.errorType = err.errors?.[0].code || TAKE_ACTION_ERROR_TYPES.REMOVED);
	}).restartable()) fetchSRCatalog;

    @(task(function* (serviceReq) {
        yield this.fetch.request(`tickets/${serviceReq.id}/associate_assets`, { method: 'PUT', body: {item_ids: [+this.args.assetDisplayId]} });
        this.serviceReq = serviceReq;
    }).restartable()) associateAsset;

    @action
    onSelectAction({selectedActionType}) {
        this.fetchSRCatalog.perform(selectedActionType);
    }

    @action
    onModelSaveCallback(serviceReq) {
        this.associateAsset.perform(serviceReq);
    }
}