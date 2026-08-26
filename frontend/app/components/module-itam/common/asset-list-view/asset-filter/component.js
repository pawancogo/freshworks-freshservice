import Component from '@glimmer/component';
import { action, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { or, and, reads } from 'macro-decorators';
import translatePaths from 'freshservice/utils/translate-path-value';
import { jsonStringify } from 'freshservice/utils/common';
import { FIILTER_NONE_OPTION_FIELD_TYPES, FILTER_FIELD_ORDER, FILTER_FORM_TYPE } from 'freshservice/constants/assets/asset-filter-view';
import { FIELD_LABEL_MAP, QUERY_REQUEST_TYPE } from 'freshservice/constants/assets/asset-list-view';
import { tracked } from '@glimmer/tracking';

export default class ModuleItamCommonAssetFilter extends Component {
    @service moduleFields;
    @service store;
    @service intl;
    @service currentUser;
    @service currentAccount;
    @service columnCustomizer;
    @service('agents-groups') agentsGroupsService;
    @service('assets') assetsService;

    @or('args.moduleConfig.rootModule', 'args.moduleConfig.module') module;
    @and('agentsGroupsService.isFinished', 'args.initialLoading') isRequiredDataFetched;
    @reads('args.selectedView.queryHash') queryHash;

    @tracked displayHierarchicalView = false;
    @tracked modelSchema;
    @tracked assetTypeId = this.args.assetTypeId;
    filterFormType = FILTER_FORM_TYPE;

    @computed('args.fetchAssetTypeFields.lastPerformed.isFinished')
    get isFilterLoading() {
        return !this.args.fetchAssetTypeFields.lastPerformed?.isFinished;
    }

    get moduleConfig() {
        return {
            ...this.args.moduleConfig,
            module: this.module
        }
    }

    get assetTypeList() {
        return this.assetsService.getAssetTypeList(this.args.assetRefId);
    }

    get changeFormAttributes() {
        return Array.from(this.assetsService.filterInputFormAttributes);
    }

    get formOptions() {
        const filterNoneOptions = [...FIILTER_NONE_OPTION_FIELD_TYPES];
        if (this.currentAccount.hasFeature('department_search')) filterNoneOptions.splice(0, 1);
        return {
            skipLocationCheck: true,
            fieldOrder: FILTER_FIELD_ORDER,
            labelMap: translatePaths(FIELD_LABEL_MAP, this.intl),
            filterNoneOption: {
                label: this.intl.t('fs.common.none'),
                fieldTypes: filterNoneOptions
            }
        }
    }

    @action
    onNodeClick(node) {
        this.onFieldChange(this.modelSchema, 'asset_type', node.id);
        this.displayHierarchicalView = false;
    }

    /**
     * @description Triggered on form field change
    */
    @action
    onFieldChange(model, property, value) {
        const isInputProperty = this.assetsService.filterInputFormAttributes.has(property.replace('_operator', ''));
        if (property === 'viewHierarchy') {
            this.modelSchema = model;
            this.displayHierarchicalView = value;
        } else if (property === 'asset_type') {
            this.assetTypeId = +value;
            model.set(property, value);
            this.args.fetchAssetTypeFields.perform(this.assetTypeId);
        } else if (property === 'workspace_id') {
            // On workspace change reset, agent and group values
            model.setProperties({ workspace_id: value, agent : [], group: [] });
            this.args.fetchAssetTypeFields.perform(this.assetTypeId);
        } else if(isInputProperty) {
            if (property.endsWith('_operator') && !value) {
                // Scenario If the operator is cleared, input value is reset
                model.set(property.replace('_operator', ''), null);
            } else if (!property.endsWith('_operator') && !model.get(`${property}_operator`)) {
                // do not allow the user to update the field value if operator is not set
                model.set(property, '');
            }
        }
    }

    @action
    onResetFilter() {
        let updateListView = false;
        this.assetTypeId = -1;
        if (this.args.selectedView?.queryHash && 'queryHash' in this.args.selectedView?.changedAttributes()) {
            this.args.selectedView.rollbackAttributes();
            this.assetsService.queryHash = null;
            updateListView = true;
        }
        this.args.fetchAssetTypeFields.perform(this.assetTypeId).then(() => {
            updateListView && this.args.updateIndexPage();
            this.args.fetchColumnHeaders(true);
        });
    }

    @action
    viewQueryFormCallback() {
        if(!this.queryHash) return
        let queryHash = this.queryHash;
        const removeInvalidFilterFieldNames = new Set();
        this.changeFormAttributes.forEach(fieldName => {
            const operatorName = `${fieldName}_operator`;
            if (queryHash.filter(hash => [fieldName, operatorName].includes(hash.condition)).length !== 2) {
                removeInvalidFilterFieldNames.add(fieldName).add(operatorName);
            }
        });
        queryHash = queryHash.filter(hash => !removeInvalidFilterFieldNames.has(hash.condition));
        this.args.selectedView.queryHash = queryHash;
        this.assetsService.queryHash = jsonStringify(queryHash);
        this.assetsService.requestTriggeredFor = QUERY_REQUEST_TYPE.filter;
        this.assetsService.queryParams = {...this.assetsService.queryParams, page : 1};
        this.columnCustomizer.closeColumnCustomizer();
        this.args.fetchColumnHeaders(true);
        this.args.updateIndexPage();
    }
}
