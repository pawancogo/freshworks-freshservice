import Component from '@glimmer/component';
import { VALID_IMAGE_TYPES } from 'freshservice/constants/clients/common';

export default class ModuleClientsNewClientFields extends Component {

    validImageTypes=VALID_IMAGE_TYPES;
    
    get topClientFieldsFormSchema() {
        const { formSchema, isEditMode } = this.args;
        const isClientNameDisabled = isEditMode && this.args?.model?.isDefaultClient;
        return {
            fields: formSchema.fields.slice(0, 2).map((field) => {
                if (field.name === 'name') {
                    return {
                        ...field,
                        editable: !isClientNameDisabled
                    };
                }
                return field;
            })
        }
    }

    get bottomClientFieldsFormSchema() {
        const { formSchema } = this.args;
        return {
            fields: formSchema.fields.slice(2)
        }
    }
}