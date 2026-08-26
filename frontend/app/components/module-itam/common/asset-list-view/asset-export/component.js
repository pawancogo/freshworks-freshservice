import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, computed } from '@ember/object';
import { or } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import translatePaths from 'freshservice/utils/translate-path-value';
import { EXPORT_DEFAULT_FIELDS, EXPORT_EXCLUDED_FIELDS, EXPORT_TYPE_FORMAT_OPTIONS, EXPORT_NAME_ALIAS, ASSET_FORM_TYPES } from 'freshservice/constants/assets/asset-list-view';
import { safeJsonParse } from 'freshservice/utils/common';
import { QUERY_API_FIELD_MAP } from 'freshservice/constants/assets/asset-filter-view';

export default class ModuleItamCommonAssetTable extends Component {
    @service('assets') assetsService;
    @service store;
    @service intl;
    @service fetch;
    @service flashMessages;

    @tracked domLoaded = false;
    @tracked exportFilterModel = {
        exportingType: 'current_view',
        assetType: this.args.assetTypeId || -1,
        includeSubtypes: false
    };
    
    exportTypeFormatOptions = translatePaths(EXPORT_TYPE_FORMAT_OPTIONS, this.intl);
    exportFieldNameAlias = EXPORT_NAME_ALIAS;
    exportExcludedFields = EXPORT_EXCLUDED_FIELDS;
    defaultSelectedFields = EXPORT_DEFAULT_FIELDS;
    @or('args.moduleConfig.rootModule', 'args.moduleConfig.module') module;
    @tracked assetTypeId = this.args.assetTypeId;

    get moduleConfig() {
        return {
            ...this.args.moduleConfig,
            module: this.module
        }
    }

    get selectedTableHeaders() {
        return this.args.tableHeaders.filterBy('selected', true);
    }

    get assetTypeList() {
        return this.store.peekRecord(`${this.module}-form-field`, 'asset_type')?.choices || [];
    }

    @computed('exportFilterModel.exportingType', 'assetTypeId')
    get exportFieldList() {
        let assetTypeId = +this.assetTypeId;
        if(this.exportFilterModel.exportingType === 'current_view') {
            // If current_view is toggled back reset the assetType_id
            assetTypeId = +this.args.assetTypeId;
        }
        if(assetTypeId === -1 || !assetTypeId) {
            const rootAsset = this.assetsService.getAssetByAssetRefId(this.args.assetRefId);
            assetTypeId = +rootAsset.id;
        }
        const assetTypeFields = this.assetsService.getAssetTypeFieldsById(assetTypeId);
        return this.assetsService.prepareAssetFormFields(this.module, this.args.assetRefId, assetTypeFields, false, true, ASSET_FORM_TYPES.EXPORT).map(field => ({
            ...field,
            defaultField: field.default_field,
            fieldType: field.field_type,
            nestedFields: field.nested_fields
        }));
    }

    @computed('exportFilterModel.assetType')
    get isSubTypesVisible() {
        return this.exportFilterModel.assetType && +this.exportFilterModel.assetType !== -1;
    }p

    @(task(function* (model, fieldName, value) {
        yield this.assetsService.fetchAssetTypeFields.perform(this.module, this.args.assetRefId, +value, false);
        this.assetTypeId = +value;
    }).restartable()) onAssetTypeChange;

    @action
    onDomLoaded() {
        this.domLoaded = true;
    }

    @action
    onExportCallback(payload) {
        const reqPayload = {
            format: payload.format,
            include_subtypes: this.exportFilterModel.includeSubtypes,
            fields: [],
            export_mode: this.exportFilterModel.exportingType,
            filter_view_metadata: JSON.stringify({
				view_id: this.args.selectedView.id,
				view_name: this.args.selectedView.name,
				is_additional_filter_applied: this.args.isFilterApplied,
			}),
        };
        if(this.exportFilterModel.exportingType === 'asset_type' && +this.exportFilterModel.assetType !== -1) {
            reqPayload.ci_type_id = +this.exportFilterModel.assetType;
        } else if(this.exportFilterModel.exportingType === 'current_view') {
            this.args.updateSerializedQueryHash(payload);
            payload.query_hash = safeJsonParse(payload.query_hash)
            if(payload.query_hash?.length) {
                reqPayload.filters = payload.query_hash;
            }
        }
        this.exportFieldList.forEach(field => {
            if(field.name in payload.export_fields || field.name in payload.custom_fields) {
                const _field = {
                    name: QUERY_API_FIELD_MAP[field.name] || field.name
                };
                !isNaN(+field.id) && (_field.type_field_id = field.id);
                reqPayload.fields.push(_field);
            }
            if(field.nestedFields?.length) {
                const nestedFields = field.nestedFields.filter(
                    f => f.name in payload.export_fields || f.name in payload.custom_fields
                ).map(f => ({name: f.name, type_field_id: field.id}));
                nestedFields?.length && (reqPayload.fields = reqPayload.fields.concat(nestedFields));
            }
        });
        this.fetch.request(this.moduleConfig.API.exportFieldsURL, { method: 'POST', body: reqPayload })
            .then(() => this.flashMessages.success(this.intl.t('fs.common.export_fields.success_msg')))
            .catch(this.assetsService.showFailureToast);
        this.args.onExportCallback();
    }
}
