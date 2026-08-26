import Component from '@glimmer/component';
import { IMPORT_PARAMS_OBJECTS, VALIDATION_META_TYPE, INFO_TEMPLATE_OPTIONS, 
    MAP_FIELD_OPTIONS, UPLOAD_FILE_STEP_OPTIONS } from 'freshservice/constants/clients/list-table-config';
import resolveHostForLinks from 'freshservice/utils/resolve-host';
import { generateFieldMappingPayload } from 'freshservice/utils/clients/common';
import { inject as service } from '@ember/service';

export default class ModuleClientsImportComponent extends Component {
    @service fetch;
    
    type = this.args.importType;
    uploadFileStepOptions = UPLOAD_FILE_STEP_OPTIONS;

    generateFieldMappingPayload(...args) {
        return generateFieldMappingPayload(...args);
    }

    get importParamsObj() {
        return IMPORT_PARAMS_OBJECTS[this.type];
    }

    get infoTemplateOptions() {
        return resolveHostForLinks(INFO_TEMPLATE_OPTIONS[this.type], ['download_csv_link'], this.fetch);
    }

    get validationMeta() {
        return VALIDATION_META_TYPE[this.type];
    }

    get mapFieldOptions() {
        return MAP_FIELD_OPTIONS[this.type];
    }

}