import { hbs } from 'ember-cli-htmlbars';
import { action } from '@storybook/addon-actions';

export default {
    component: 'UiComponentsTwoColumnDynamicFormFor',
    parameters: {
        docs: {
            description: {
                component: "This component is used to render a dynamically built form same as DynamicFormFor but in a two column layout. The column for each field is calculated based on the field's position and fieldOptions.col_span property. col_span is either 1 or 2 that signifies whether the field spans across only one column or both columns."
            }
        }
    }
}

export const Default = {
    render: (
        { ...args },
        { globals: { loadTranslations } }
    ) => {
        return {
            template: hbs`
                <UiComponents::TwoColumnDynamicFormFor
                    @schema={{this.schema}}
                    @model={{this.model}}
                    @save={{this.save}}
                    @class="ember-form two-column-layout" as |f| >
                    <f.drawForm />
                </UiComponents::TwoColumnDynamicFormFor>
            `,
            context: {
                ...args,
                loadTranslations: loadTranslations(),
            },
        };
    },

    name: 'Default',

    argTypes: {
        schema: {
            description: 'Form schema that contains all the fields configuration and the form options.',
            type: {
                name: 'object',
            }
        },
        model: {
            description: 'Model that will hold the values filled in the form.',
            type: {
                name: 'object',
            }
        },
        save: {
            description: 'Form submit callback function to save the model data.',
            type: {
                name: 'function',
            }
        },
        reset: {
            description: 'Form reset callback function to rollback the model data.',
            type: {
                name: 'function',
            }
        },
        update: {
            description: 'Callback to update a field value in the model. It receives the model, field name and field value.',
            type: {
                name: 'function',
            }
        },
        class: {
            description: 'Classes that are applied on the form element. Use .two-column-layout class to render the form in two column layout.',
            type: {
                name: 'string',
            }
        },
        onFieldChange: {
            description: 'Callback to apply any logic on change of field values. It receives the field name, field config and field value as arguments.',
            type: {
                name: 'function',
            }
        },
        applyIncomingChange: {
            description: 'This callback is triggered when user accepts the incoming change on a field in case of conflict. It receives propertyName, label and conflict action as arguments.',
            type: {
                name: 'function',
            }
        },
        onFocusIn: {
            description: 'Callback triggered when the form is in focus. This can be used to initialise any service like for adding the ctrl+enter support in the form.',
            type: {
                name: 'function',
            }
        },
        submitButtonName: {
            description: 'Label for submit button of the form.',
            type: {
                name: 'string',
            }
        },
        cancelButtonName: {
            description: 'Label for cancel button of the form.',
            type: {
                name: 'string',
            }
        },
        fieldNameToHintComponentMap: {
            description: 'Map of field name to its hint component path.',
            type: {
                name: 'object',
            }
        },
        showErrors: {
            description: 'Boolean to toggle the display of field errors for the form.',
            type: {
                name: 'boolean'
            }
        },
        fieldActions: {
            description: 'A map of field name to the object containing callbacks for createNewOption, createNewItem, search for auto-complete field etc.',
            type: {
                name: 'object',
            }
        }
        
    },

    args: {
        schema: {
            formOptions: {
                "reApplyValidations": true,
                "formId": "new-form",
            },
            fields: [
                {
                    "fieldType": null,
                    "type": 1001,
                    "formId": 29000057099,
                    "formservFieldName": null,
                    "name": "cf_single_line_text",
                    "columnName": "cf_str05",
                    "label": "Normal Single Line Text after a section",
                    "custom": true,
                    "editable": true,
                    "position": 1,
                    "deleted": false,
                    "visible": true,
                    "builder": true,
                    "validatable": true,
                    "hint": null,
                    "fieldClass": null,
                    "regex": {},
                    "required": false,
                    "link": null,
                    "placeholder": "Enter single line text",
                    "dataStore": null,
                    "fieldOptions": {
                        "col_span": 1,
                        "allowClear": true,
                        "escapeOptionText": true
                    },
                    "parent": null,
                    "choices": [],
                    "inputType": "text-field"
                },
                {
                    "fieldType": null,
                    "type": 1021,
                    "formId": 29000057099,
                    "formservFieldName": null,
                    "name": "cf_number",
                    "columnName": "cf_bigint01",
                    "label": "Number",
                    "custom": true,
                    "editable": true,
                    "position": 2,
                    "deleted": false,
                    "visible": true,
                    "builder": true,
                    "validatable": true,
                    "hint": null,
                    "fieldClass": null,
                    "regex": {},
                    "required": false,
                    "link": null,
                    "placeholder": "Enter number",
                    "dataStore": null,
                    "fieldOptions": {
                        "col_span": 1,
                        "allowClear": true,
                        "escapeOptionText": true
                    },
                    "parent": null,
                    "choices": [],
                    "inputType": "text-field"
                },
                {
                    "fieldType": null,
                    "type": 1008,
                    "formId": 29000057099,
                    "formservFieldName": null,
                    "name": "cf_paragraph",
                    "columnName": "cf_text01",
                    "label": "Paragraph",
                    "custom": true,
                    "editable": true,
                    "position": 3,
                    "deleted": false,
                    "visible": true,
                    "builder": true,
                    "validatable": true,
                    "hint": null,
                    "fieldClass": null,
                    "regex": {},
                    "required": false,
                    "link": null,
                    "placeholder": "Enter paragraph",
                    "dataStore": null,
                    "fieldOptions": {
                        "col_span": 2,
                        "allowClear": true,
                        "escapeOptionText": true
                    },
                    "parent": null,
                    "choices": [],
                    "inputType": "textarea-field"
                },
                {
                    "fieldType": null,
                    "type": 1009,
                    "formId": 29000057099,
                    "formservFieldName": null,
                    "name": "cf_url",
                    "columnName": "cf_str10",
                    "label": "URL",
                    "custom": true,
                    "editable": true,
                    "position": 5,
                    "deleted": false,
                    "visible": true,
                    "builder": true,
                    "validatable": true,
                    "hint": null,
                    "fieldClass": null,
                    "regex": {},
                    "required": false,
                    "link": null,
                    "placeholder": "Enter URL",
                    "dataStore": null,
                    "fieldOptions": {
                        "col_span": 1,
                        "allowClear": true,
                        "escapeOptionText": true
                    },
                    "parent": null,
                    "choices": [],
                    "inputType": "url-field"
                },
                {
                    "fieldType": null,
                    "type": 1007,
                    "formId": 29000057099,
                    "formservFieldName": null,
                    "name": "cf_date_with_time",
                    "columnName": "cf_date02",
                    "label": "Date with time",
                    "custom": true,
                    "editable": true,
                    "position": 6,
                    "deleted": false,
                    "visible": true,
                    "builder": true,
                    "validatable": true,
                    "hint": null,
                    "fieldClass": null,
                    "regex": {},
                    "required": false,
                    "link": null,
                    "placeholder": "",
                    "dataStore": null,
                    "fieldOptions": {
                        "col_span": 1,
                        "allowClear": true,
                        "escapeOptionText": true,
                        "dateFormat": "DD MMM, YYYY",
                        "twentyFourHrFormat": false
                    },
                    "parent": null,
                    "choices": [],
                    "inputType": "date-time-split-field"
                }
            ]
        },
        model: {
            customField: {
                cf_single_line_text: '',
                cf_number: 2,
                cf_paragraph: '',
                cf_url: '',
                cf_date_with_time: null
            }
        },
        save: () => action('Form submit button clicked')()
    }
};

