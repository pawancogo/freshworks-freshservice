window.SubflowUtils = (function() {
    'use strict';

    const _isGridAvailable = editor => !!(editor && editor.grid);

    const hasNode = nodeType => window.SUBFLOW.NODE_NAMES.hasOwnProperty(nodeType);

    // Subflow-specific layout utilities
    const getNodePosition = (col, row = 1) => ({
        x: window.GRID.BASE_X + (col - 1) * window.GRID.COL_WIDTH,
        y: window.GRID.BASE_Y + (row - 1) * window.GRID.ROW_HEIGHT
    });

    const calculateLineHeight = maxRow => {
        const spacing = window.GRID.ROW_SPACING || window.GRID.ROW_HEIGHT;
        return (window.GRID.NODE_HEIGHT * maxRow) + (spacing * (maxRow - 1));
    };

    const updateLineHeight = (container, lineHeight) => {
        if (container && container[0]) {
            container[0].style.setProperty('--subflow-line-height', lineHeight + 'px');
        } else if (container && container.style) {
            container.style('--subflow-line-height', lineHeight + 'px');
        }
    };

    // Subflow-specific grid utilities
    const filterNodes = (nodes, excludeIds = [], editor) => {
        if (!_isGridAvailable(editor)) {
            return nodes.filter(n => !excludeIds.includes(n.id));
        }
        
        const realNodes = [];
        for (const node of nodes) {
            if (!excludeIds.includes(node.id)) {
                realNodes.push(node);
            }
        }
        return realNodes;
    };

    const getMaxCol = editor => {
        if (!_isGridAvailable(editor)) return 1;
        
        let maxCol = 1;
        const gridKeys = Object.keys(editor.grid);
        for (const gridKey of gridKeys) {
            const gridObj = editor.grid[gridKey];
            if (gridObj && gridObj.node_present && gridObj.node_data) {
                const col = Math.floor((gridObj.node_data.x - window.GRID.BASE_X) / window.GRID.COL_WIDTH) + 1;
                if (col > maxCol) maxCol = col;
            }
        }
        return maxCol;
    };

    const getMaxRow = editor => {
        if (!_isGridAvailable(editor)) return 1;
        
        let maxRow = 1;
        const gridKeys = Object.keys(editor.grid);
        for (const gridKey of gridKeys) {
            const gridObj = editor.grid[gridKey];
            if (gridObj && gridObj.node_present && gridObj.node_data) {
                const row = Math.floor((gridObj.node_data.y - window.GRID.BASE_Y) / window.GRID.ROW_HEIGHT) + 1;
                if (row > maxRow) maxRow = row;
            }
        }
        return maxRow;
    };

    const toggleValidationBanner = (show) => {
        const bannerEle = jQuery('.io-config-error-banner');
        if (!show) {
            bannerEle.addClass('hide');
            return;
        }

        bannerEle.removeClass('hide');
        // here we are counting the errors without considering the 'select2-container' element, since
        // the error class is already applied to the underlying <select> element, so this cause incorrect count
        const errorCount = jQuery('.io-config-form .error:not(.select2-container)').length;
        if (errorCount === 0) {
            toggleValidationBanner(false);
            return;
        }
        const errorText = I18n.t('js_translations.workflows.subflows.error.io_error_banner', { count: errorCount });
        bannerEle.html(errorText);
    };

    const _buildCustomObjectChoice = (nodeId, config) => {
        const subflowData = workflowEditor.subflowHash[nodeId] || {};
        const configData = subflowData[config.key] || [];
        const primaryChoices = configData[1] || [];

        const choice = primaryChoices.find(item => item.visible);
        if (!choice) return null;

        let fieldType = choice.field_type || choice.domtype;
        if (fieldType === "custom_dropdown") fieldType = "dropdown";

        return Object.assign({}, choice, {
            field_type: fieldType,
            // this is to distinguish from regular reader fields, since Standard objects's operatortype is also 'reader'
            is_non_reader: true
        });
    };

    const _buildSubflowChoice = (config) => {
        const configMap = window.SUBFLOW.FIELD_CONFIG_MAPPING[config.type];

        if (!configMap) {
            return {
                id: config.key,
                name: config.key,
                value: config.label,
                disabled: true
            };
        }

        return {
            domtype: configMap.domtype,
            field_type: configMap.domtype,
            id: config.key,
            name: config.key,
            value: config.label,
            operatortype: configMap.operatortype,
            visible: true
        };
    };

    const createDropdownChoices = (data, dataKey) => {
        const nodeId = data.wf_node;
        const configList = data[dataKey] || [];
        const choices = [];

        configList.forEach(config => {
            if (config.type === 6) {
                const choice = _buildCustomObjectChoice(nodeId, config);
                if (choice) choices.push(choice);
                return;
            }

            const choice = _buildSubflowChoice(config);
            choices.push(choice);
        });

        return choices;
    };

    const _getNestedPlaceholders = (wfNode, labelKey, data) => {
        const subflowData = workflowEditor.subflowHash[wfNode] || {};
        const configData = subflowData[data.key] || [];
        const availableChoices = configData[0] || [];
        const placeholders = [];

        for (let i = 0; i < availableChoices.length; i++) {
            const choice = availableChoices[i];
            const categoryKey = choice.placeholder_name ? '.' + choice.placeholder_name : '';
            const placeholderKey = `{{${labelKey}.${data.key}${categoryKey}}}`;
            const placeholderValue = `${choice.placeholder_value}`.trim();
            const placeholderItem = [placeholderKey, placeholderValue, "", placeholderValue];
            placeholders.push(placeholderItem);
        }

        return placeholders;
    };

    const constructPlaceholder = (labelKey, data, wfNode) => {
        if (data.type === 6) {
            const nestedPlaceholders = _getNestedPlaceholders(wfNode, labelKey, data);
            if (nestedPlaceholders.length) {
                return nestedPlaceholders;
            }
        }

        const defaultPlaceholder = [
            `{{${labelKey}.${data.key}}}`, data.label, "", data.key
        ];
        return [defaultPlaceholder];
    };

    // ============= VALUE FIELD PROCESSING UTILITIES =============

    const convertFSObjectToSubflowChoice = (fsObj) => {
        const fsObjectHash = workflowPristineData.subflow_choices;
        const moduleNames = [workflow_module + '_fields'];
        if (workflow_module === 'task') moduleNames.push(task_parent_module + '_fields');

        let choice;
        if (fsObj.name === "custom_objects") {
            const data = fsObjectHash.business_object;
            choice = data.find(item => item.name == fsObj.value);
        }
        else if (moduleNames.includes(fsObj.name)) {
            const data = fsObjectHash.dropdown_field.find(field => field.name === fsObj.name).fields;
            choice = data.find(item => item.name === fsObj.value);
        }
        else {
            const data = fsObjectHash.standard_object;
            choice = data.find(item => item.name === fsObj.name);
        }
        return Object.assign({}, choice || {});
    };

    const getFieldDomType = (configType) => {
        const mapping = window.SUBFLOW.FIELD_CONFIG_MAPPING[configType];
        if (mapping) {
            // Convert from our domtype format to SubflowFieldProcessor expected format
            switch (mapping.domtype) {
                case 'text': return 'TEXT';
                case 'number': return 'NUMBER';
                default: return 'TEXT';
            }
        }
        return 'TEXT';
    };

    const getFilterFieldName = (fsObj) => {
        return (fsObj && fsObj.name === 'custom_objects') ? 'record_id' : 'id';
    };

    // Create fieldsJSON for specific field name
    const createFieldsJSONForField = (fieldName, fsObj, configType) => {
        if (configType == 6) {
            const fieldObject = SubflowUtils.convertFSObjectToSubflowChoice(fsObj);
            if (jQuery.isEmptyObject(fieldObject)) return;
            fieldObject.name = fieldName;
            fieldObject.choices = [];
            fieldObject.fieldCategory = fsObj.name;
            return [fieldObject];
        }

        const domType = getFieldDomType(configType);
        const fieldObject = {
            name: fieldName,
            type: domType,
            label: fieldName,
            visible: true,
            choices: [],
            field_options: {}
        };
        
        return [fieldObject];
    };

    // Initialize filter with config
    const initializeFilterWithConfig = (configRow, filterConfig, fieldName, containerSelector, filterIdPrefix, options) => {
        const valueContainer = configRow.find(containerSelector);
        
        // Create filter container
        const filterId = filterIdPrefix + configRow.attr('data-index');
        const filterHtml = '<div id="' + filterId + '" class="subflow-value-filter"></div>';
        
        // Replace input with filter
        valueContainer.html(filterHtml);
        
        const valueOnlyConfig = {
            hide_field_name: true,
            hide_operator: true,
            default_field: fieldName,
            default_operator: 'is',
            value_only_mode: true
        };
        
        // Add optional config-specific options (like hide_add_row, hide_delete_row)
        if (options) {
            Object.assign(valueOnlyConfig, options);
        }
        
        const finalFilterConfig = jQuery.extend(true, {}, filterConfig, valueOnlyConfig);

        // Cache filterConfig for this row for later value extraction
        valueContainer.data('finalFilterConfig', finalFilterConfig);
        
        const filterContainer = valueContainer.find('#' + filterId);
        
        // Initialize conditionFilter
        filterContainer.conditionFilter(finalFilterConfig);
        
        setTimeout(_bindFilterInputEvents.bind(this, configRow), 100);
    };

    // Initialize value field with SubflowFieldProcessor
    const initializeValueField = (configRow, typeSelector, containerSelector, filterIdPrefix, options, fsObj) => {
        const valueContainer = configRow.find(containerSelector);
        
        const fieldName = getFilterFieldName(fsObj);
        const configType = typeSelector ? configRow.find(typeSelector + ' :selected').data('type') : valueContainer.attr('data-field-type');
        
        if (!configType) return;

        // Create simple subflowFields for this field
        const subflowFields = createFieldsJSONForField(fieldName, fsObj, configType);
        if (!subflowFields) return;

        // Always call SubflowFieldProcessor.generateFilterConfig (no caching)
        const filterConfig = window.SubflowFieldProcessor.generateFilterConfig(subflowFields);

        initializeFilterWithConfig(configRow, filterConfig, fieldName, containerSelector, filterIdPrefix, options);
    };

    // Set data function to populate saved filter configurations
    const initializeValueFieldWithData = (configRow, rowData, containerSelector) => {
        const valueContainer = configRow.find(containerSelector);
        const typeSelector = configRow.find('select.config-type');
        const configType = typeSelector.length
            ? typeSelector.find(':selected').data('type')
            : valueContainer.attr('data-field-type');

        if (!configType) return;

        const fsObject = rowData.fs_object;
        const fieldName = getFilterFieldName(fsObject);
        let filterData = rowData.value;
        if (configType != 6) {
            // When configType is not 6, the field is a primitive type and its value is a string.
            // Convert it into the format expected by the conditionalFilter component.
            filterData = { name: fieldName, operator: "is", value: filterData };
        }

        const subflowFields = createFieldsJSONForField(fieldName, fsObject, parseInt(configType));
        if (!subflowFields) return;

        const isMapping = configRow.closest('.mapping-form').length > 0;
        const filterIdPrefix = isMapping ? 'subflow-node-filter-' : 'subflow-filter-';
        const options = isMapping ? {} : { hide_add_row: true, hide_delete_row: true };

        const filterConfig = window.SubflowFieldProcessor.generateFilterConfig(subflowFields, filterData);
        
        initializeFilterWithConfig(configRow, filterConfig, fieldName, containerSelector, filterIdPrefix, options);
    };

    // Add parent node information to subflow filter data (shared between config and node)
    const addNodesToSubflowFilter = (filterRow, options = {}) => {
        function addNodeToSubflowFilter(nodeType) {
            const node = filterRow.parent_value && window.workflowEditor.nodes.find(function(obj) {
                return window.WF_UTILS.getPrefixLabel(nodeType, obj.label_id + ' - ' + obj.label) === filterRow.parent_value;
            });
            if (node) {
                filterRow.parent_node_id = node.wf_node;
                filterRow.parent_type = nodeType;
            }
        }

        // Default node types to process
        const defaultNodeTypes = ['orchestration', 'subflow', 'input', 'expression', 'reader', 'parser', 'webrequest'];
        
        // Allow custom node types or use defaults
        const nodeTypesToProcess = options.nodeTypes || defaultNodeTypes;
        
        // Check orchestration feature flag if provided
        const shouldIncludeOrchestration = options.orchestrationFeature !== false; // default true unless explicitly false
        
        for (const nodeType of nodeTypesToProcess) {
            // Skip orchestration if feature flag is disabled
            if (nodeType === 'orchestration' && !shouldIncludeOrchestration) {
                continue;
            }
            addNodeToSubflowFilter(nodeType);
        }
    };

    const _bindFilterInputEvents = (configRow) => {
        const clearSrField = () => {
            // When the user focuses on a filter input and selects "Service Request Fields → Custom Fields",
            // the "sr_field" class is added to the filter element. However, this class may remain even if the user
            // doesn't complete the selection. To prevent inconsistent state, always remove the "sr_field" class on focus.
            if(jQuery(".io-config-form .filter.sr_field").removeClass('sr_field').length) {
                // Close the Custom Fields dialog as well
                jQuery('.x_close_sr').trigger('click');
            }
        };
        // Call for the initial focus as well
        clearSrField();

        // Ensures that only one placeholder popup is visible at a time.
        // If a filter input is focused while another popup is open,
        // blur the other inputs and hide their popup.
        configRow.find('.filter-autosuggest').on('focus', function (e) {
            const currentInput = jQuery(e.currentTarget);
            jQuery('.io-config-form .filter-autosuggest')
                .not(currentInput)
                .trigger('blur');
            WF_UTILS.hidePlaceholderDialog();

            // Call on focus
            clearSrField();
        });
    };

    return {
        hasNode,
        getNodePosition,
        calculateLineHeight,
        updateLineHeight,
        filterNodes,
        getMaxCol,
        getMaxRow,
        toggleValidationBanner,
        createDropdownChoices,
        constructPlaceholder,
        // Value field processing functions
        convertFSObjectToSubflowChoice,
        initializeValueField,
        initializeValueFieldWithData,
        addNodesToSubflowFilter
    };
})(); 