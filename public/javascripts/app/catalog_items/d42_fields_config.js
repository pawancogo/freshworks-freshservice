/**
 * D42 Fields Configuration
 * Configuration for D42 CI selector fields
 */
var D42FieldsConfig = [
    {
        "name": "device_type_id",
        "model": "device_type_id",
        "autocomplete": false,
        "label": I18n.t('js_translations.d42.ci_type.label'),
        "field_type": "choiceList",
        "choices": {
            1: I18n.t('js_translations.d42.ci_type.options.unknown'),
            2: I18n.t('js_translations.d42.ci_type.options.physical'),
            3: I18n.t('js_translations.d42.ci_type.options.virtual'),
            4: I18n.t('js_translations.d42.ci_type.options.cluster')
        }
    },
    {
        "name": "physical_sub_type",
        "model": "physical_sub_type",
        "autocomplete": true,
        "label": I18n.t('js_translations.d42.physical_sub_type.label'),
        "field_type": "choiceList",
        "choice_identifier": "id",
        "choices": [],
        "nested_fields": [],
        "default_field": true,
        "result_key": "results"
    },
    {
        "name": "hardware_model_id",
        "model": "hardware_model_id",
        "autocomplete": true,
        "label": I18n.t('js_translations.d42.product.label'),
        "field_type": "choiceList",
        "choice_identifier": "id",
        "choices": [],
        "nested_fields": [],
        "default_field": true,
        "result_key": "results"
    }
];

