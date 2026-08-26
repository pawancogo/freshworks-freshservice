// Constants used in expr_builder for formula field expression builder
var EXP_BUILDER_CONSTANTS = {
    // Expression node output return types
    EXPR_OUTPUT_TYPES: {'text': 'string', 'number': 'number', 'boolean': 'boolean', 'date': 'date', 'date_time': 'date_time', 'decimal': 'decimal' },

    // expression sample values
    EXPR_SAMPLE_VALUES: {'String': '‘Freshservice’', 'Numeric': 1234, 'Boolean': 'True/False', 'ISO Date (yyyy-mm-dd)': '‘2022-01-02’', 'ISO DateTime (yyyy-mm-ddThh:mm:ssZ)': '‘2022-01-02T12:24:30Z’'},

    // Function type for expression node
    EXPR_FUNC_TYPES: {1: I18n.t('js_translations.workflow_expression.arithmetic'), 2: I18n.t('js_translations.workflow_expression.logical'), 3: I18n.t('js_translations.workflow_expression.string'), 4: I18n.t('js_translations.workflow_expression.maths'), 5: I18n.t('js_translations.workflow_expression.date'), 6: I18n.t('js_translations.workflow_expression.if') }
};
