/**
 * Subflow Field Processor - Modernized workflow 2.0 util
 * Extracted field processing logic with modern JS and proper naming conventions
 */

window.SubflowFieldProcessor = (function() {
    'use strict';

    // Constants - moved outside for better organization
    const SOURCE_MAPPING = {
        '-1': '/search/autocomplete/custom_objects?q=',
        0: '/cmdb/items/itil_dialog_search.json?sSearch=',
        1: '/search/autocomplete/requesters?q=',
        2: '/search/autocomplete/agents?q=',
        3: '/search/autocomplete/departments?q=',
        4: '/search/autocomplete/catalog_items.json?workspace_id={{workspace_id}}&q=',
        5: '/search/autocomplete/agent_groups?workspace_id={{workspace_id}}&q=',
        7: '/search/autocomplete/cabs?q='
    };

    const LOOKUP_MAPPING = {
        '-1': 'custom_objects',
        0: 'asset',
        1: 'requester_id',
        2: 'owner_id',
        3: 'department_id',
        4: 'requested_catalog_items',
        5: 'group_id',
        6: 'locations',
        7: 'cabs'
    };

    /**
     * Get source mapping with workspace ID interpolated
     */
    function getSourceMapping() {
        const workspaceId = (workflowModal && workflowModal.workspace_data && workflowModal.workspace_data.current) || '';
        const mapping = {};
        for (const key in SOURCE_MAPPING) {
            mapping[key] = SOURCE_MAPPING[key].replace('{{workspace_id}}', workspaceId);
        }
        return mapping;
    }

    /**
     * Add external sources such as READER, SUBFLOW with the existing choices
     */
    function addExternalChoices(boDomChoices) {
        let externalChoices = [];
        const store = (workflowModal && workflowModal.store) || {};

        // Add READER options
        let readerOptions = store.reader_reader_options || [];
        readerOptions = JSON.parse(JSON.stringify(readerOptions));  // deep copy to avoid mutation
        externalChoices = externalChoices.concat(readerOptions);

        if (!window.isSubflow) {
            // Add SUBFLOW options
            let subflowOptions = store.subflow_reader_options || [];
            subflowOptions = JSON.parse(JSON.stringify(subflowOptions));    // deep copy to avoid mutation
            externalChoices = externalChoices.concat(subflowOptions);
        }

        for (const choice of externalChoices) {
            boDomChoices[choice.id] = choice;
        }
    }

    /**
     * Process dropdown field type
     */
    function processDropdownField(boDomChoices, field, boFieldTypes) {
        const choices = [];
        for (const key in boDomChoices) {
            // Only process dropdown fields for the current workflow_module (e.g., ticket_fields, problem_fields, change_fields)
            if (['requester_fields', 'requested_for_fields', 'service_request_fields'].includes(key)) continue;

            const boChoice = boDomChoices[key];
            if (!boChoice || !boChoice.domtype) continue;

            if (workflow_module === 'task') {
                // - If the selected dropdown field belongs to "task_fields" then populate the task fields and Subflow fields only.
                // - If the field belongs to "ticket_fields" then hide the task fields and show remaining choices.
                if (field.fieldCategory === 'task_fields' && (key !== 'task_fields' && boChoice.type !== 'subflow')) continue;
                else if (field.fieldCategory === 'ticket_fields' && key === 'task_fields') continue;
            }

            const objChoices = {};
            let domTypes = [];
            for (const boFieldType of boFieldTypes) {
                domTypes = domTypes.concat(boChoice.domtype[boFieldType] || []);
            }
            if (domTypes.length > 0) {
                domTypes.forEach(type => {
                    objChoices[type] = boChoice.choices[type];
                });
                boChoice.choices = objChoices;
                choices.push(boChoice);
            }
        }
        return choices;
    }

    /**
     * Process Standard Object field type
     */
    function processStandardObjectField(boDomChoices, field) {
        const choices = [];
        const boFieldType = field.source_type;
        const boId = field.id;

        for (const key in boDomChoices) {
            const boChoice = boDomChoices[key];
            if (!boChoice || !boChoice.source) continue;

            const sourceType = boChoice.source[boFieldType];
            if (!Array.isArray(sourceType) || sourceType.length === 0) continue;

            const objChoices = {};
            const pushDataToChoices = (data) => {
                if (!Array.isArray(data)) return;
                data.forEach(choice => {
                    if (boChoice.choices && boChoice.choices[choice]) {
                        objChoices[choice] = boChoice.choices[choice];
                    }
                });
            };

            if (boFieldType === "custom_object") {
                // special handling for custom_object
                sourceType.forEach(co => {
                    if (boId && co.bo_id != boId) return; // filter for exact custom object
                    pushDataToChoices(co.value);
                });
            } else {
                // default case: array of strings
                pushDataToChoices(sourceType);
            }

            if (!jQuery.isEmptyObject(objChoices)) {
                boChoice.choices = objChoices;
                choices.push(boChoice);
            }
        }

        return choices;
    }

    /**
     * Process text/number field type
     */
    function processTextNumberField(boFieldType) {
        const choices = [];
        const enterText = translate('enter');
        const fieldTypeText = translate(boFieldType.toLowerCase());
        const placeholderText = I18n.t("js_translations.filter_component.placeholders.placeholders");
        const label = `${enterText} ${fieldTypeText} / ${placeholderText}`;
        
        choices.push({
            label: label,
            type: boFieldType,
            name: 'enter_input',
            choices: []
        });
        return choices;
    }

    /**
     * Process fields and generate FilterConfig for conditionFilter compatibility
     */
    function generateFilterConfig(fields, initData) {
        // Get dynamic source mapping with workspace ID
        const sourceMapping = getSourceMapping();
        const lookupMapping = LOOKUP_MAPPING;
        
        // Initialize tracking arrays
        const searchFields = [];
        const searchableUrls = {};
        const nestedLocation = [];
        
        // Subflow doesn't support the date type, so we skip date placeholders
        const datePlaceholders = [];

        // By default we are supporting the 'is' operator only
        const operatorsList = {
            'choicelist': ['is']
        };
        
        fields.forEach(field => {
            const nestedChoices = field.choices;
            const nestedLabel = field.meta;
            const boDomChoices = JSON.parse(JSON.stringify(window.workflowPristineData)).readers;
            const boFieldType = ((field.type === 'AUTO_COMPLETE' || field.type === 'SECTION') && 
                                field.field_options && field.field_options.field_type === '2') ? "DROPDOWN" : field.type;

            // Add external choices such as READER, SUBFLOW
            addExternalChoices(boDomChoices);
            
            let childChoices = [];
            
            // Process field based on type
            if (['TEXT', 'NUMBER'].includes(boFieldType)) {
                childChoices = processTextNumberField(boFieldType);
                field.choices = {"choices": childChoices};
                return; // Skip further processing for text/number fields, since "Enter Text / Placeholder" only applies
            }
            else if (['AUTO_COMPLETE', 'RELATIONSHIP'].includes(boFieldType)) {
                childChoices = processStandardObjectField(boDomChoices, field);
            }
            else {
                const boFieldTypes = [boFieldType];
                // Special handling: when the domType is SECTION, consider NESTED_FIELD type also.
                // Since in Subflow, NESTED_FIELD is treated as SECTION.
                if (boFieldType === "SECTION") boFieldTypes.push("NESTED_FIELD");
                childChoices = processDropdownField(boDomChoices, field, boFieldTypes);
            }

            // Configure field choices
            const processedChoices = {"choices": childChoices};
            
            // Check if it's a autocomplete field (source_id 6) vs shared fields dropdown (also source_id 6)
            // Autocomplete fields have field_type '1', shared fields have field_type '2' (dropdown)
            if (field.field_options && field.field_options.source_id === '6' && field.field_options.field_type === '1') {
                nestedLocation.push(field.name);
                field.location_choices = field.choices;
                field.choices = processedChoices;
                field.lookup_type = lookupMapping[field.field_options.source_id];
            } else {
                const singleChoices = {};
                if (field.choices && Array.isArray(field.choices)) {
                    field.choices.forEach(choice => {
                        singleChoices[choice.id] = choice.value;
                    });
                }
                field.choices = Object.assign(processedChoices, singleChoices);
            }

            // Set lookup type and search fields
            if (['AUTO_COMPLETE', 'RELATIONSHIP', 'SECTION'].includes(field.type) && 
                field.field_options && field.field_options.field_type === '1' && field.field_options && field.field_options.source_id !== '6') {
                field.lookup_type = lookupMapping[field.field_options.source_id];
                searchFields.push(field.name);
                searchableUrls[field.name] = sourceMapping[field.field_options.source_id];
            } else if (field.field_options && field.field_options.field_type && 
                        window.WORKFLOW_CONSTANTS.DEPENDENT_KEYS.includes(field.field_options.field_type)) {
                field.field_type = 'nested_field';
                field.nested_choices = nestedChoices;
                field.nested_label = nestedLabel;
            }
        });

        // Create filter configuration
        const filterConfig = {
            'fieldsJSON': fields,
            'ops_list': operatorsList,
            'date_placeholders': datePlaceholders,
            'date_format': window.date_format,
            'is_sidebar': true,
            'set_data': initData ? [initData] : [],
            'searchable_fields': searchFields,
            'search_urls': searchableUrls,
            'meta_data': initData ? (initData.meta_data || {}) : {},
            'show_empty_row': true,
            'nestedLocations': nestedLocation,
            'sr_meta_data': initData ? (initData.sr_meta_data || {}) : {},
            'multilevel_nested_field': true,
            'text_placeholder': true
        };

        // Return filter configuration to caller
        return filterConfig;
    }

    // Public API
    return {
        generateFilterConfig
    };
})();
