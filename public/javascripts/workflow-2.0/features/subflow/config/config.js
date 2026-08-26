/**
 * wfSubflowConfig - Handles subflow input/output configuration forms
 * Feature: Subflow
 * Context: Configuration
 * 
 * Purpose: 
 * - Render input/output config forms
 * - Handle dynamic row management (add/delete)
 * - Manage max row configuration
 * - Handle data formatting and form submission
 * - Set node placeholders data
 */
class wfSubflowConfig {
    constructor(editor, filter) {
        window.WorkflowUtils.defineProtectedProperty(this, 'editor', editor);
        window.WorkflowUtils.defineProtectedProperty(this, 'filter', filter);

        this.SUBFLOW_INPUT_PLACEHOLDER = translate('input_placeholder');
        this.data = null;
        this.maxRows = window.SUBFLOW.MAX_CONFIG;
        this._initialize();
    }

    _initialize() {
        const gridNodes = this.editor.nodes || [];
        if (gridNodes.length) {
            const firstNode = gridNodes[0];
            if (firstNode.block_type === window.SUBFLOW.NODES[0] &&
                typeof firstNode.input_data !== 'undefined') {
                this.setData(firstNode);
                return;
            }

            if (firstNode.is_new === true) {
                setTimeout(() => {
                    jQuery(`#${firstNode.id} > div`).trigger('click');
                });
            }
        }
    }

    // set output node placeholders and refresh
    _configPlaceholders() {
        if (this.filter.ruletype === 'output') {
            // Remove existing SR custom fields section if any, and re-render
            jQuery('#wf-sr-fields').remove();
            const srCustomFields = JST[this.filter.templatepath['custom_fields']]({ placeholders: this.filter.placeholders[this.filter.module], context: this.filter });
            jQuery('.workflow-modal').prepend(srCustomFields);

            const node = jQuery('.node[block-type="OUTPUT"]');

            // Initialize store arrays for reader options
            this.filter.store.webrequest_reader_options = [];
            this.filter.store.parser_reader_options = [];
            this.filter.store.expression_reader_options = [];
            if(this.filter.orchestration_feature){
                this.filter.store.orch_reader_options = [];
            }

            contextNodeService.displayStageLevelReaders(null, this.filter.module, null, 'output');
            
            if(this.filter.orchestration_feature){
                contextNodeService.dropdownItems.call(this.filter, null, this.filter.module, node, 'orchestration', 'output');
                contextNodeService.contextPlaceholders(null, this.filter.module, null, 'orchestration', 'output');
            }
            
            contextNodeService.dropdownItems.call(this.filter, null, this.filter.module, node, 'parser', 'output');
            contextNodeService.contextPlaceholders(null, this.filter.module, null, 'parser', 'output');
            
            contextNodeService.dropdownItems.call(this.filter, null, this.filter.module, node, 'webrequest', 'output');
            contextNodeService.contextPlaceholders(null, this.filter.module, null, 'webrequest', 'output');
            
            contextNodeService.dropdownItems.call(this.filter, null, this.filter.module, node, 'expression', 'output');
            contextNodeService.contextPlaceholders(null, this.filter.module, null, 'expression', 'output');
            
            contextNodeService.contextPlaceholders(null, this.filter.module, null, 'input', 'output');

            WF_UTILS.refreshPlaceholders(this.filter);
        }
    }

    _configModalHeader(ruletype) {
        const modalTitle = jQuery(this.filter.modal_title);
        const title = I18n.t(`js_translations.workflows.subflows.config.${ruletype}.title`);

        modalTitle.html(`<span class="wf-icon ficon-wf-${ruletype}"></span> ${title}`);

        if (this.data) {
            modalTitle.prev().removeClass('hide');
            this.editor.movingNodes = {};
        } else {
            modalTitle.prev().addClass('hide');
        }
    }

    _postData(configs, ruletype, isOutput) {
        const data = {};

        data[`${ruletype}_data`] = configs;
        // For the very first time, ensure both input_data and output_data keys are present
        if (!isOutput && !this.data) {
            data.output_data = [];
        }

        return data;
    }

    renderModal(data) {
        this.setData(data);
        const modal = jQuery(this.filter.modal);
        const modalBody = jQuery(this.filter.modal_body);
        const ruletype = this.filter.ruletype;
        const configs = (this.data || {})[ruletype + '_data'] || [];

        this._configModalHeader(ruletype);
        this._configPlaceholders();

        modalBody.html(JST['workflow-2.0/templates/subflow/config/io-config']({
            configs,
            isOutput: ruletype === 'output',
            ruletype
        }));
        modal.attr('data-node', ruletype);
        modal.modal('show');
        
        // Set saved data for output configurations
        if (window.loopNodeEnabled && ruletype === 'output' && configs.length > 0) {
            setTimeout(() => {
                this._populateSavedData(configs);
            }, 0); // Wait for modal to fully render
        }
    }

    setData(data) {
        this.data = data;
    }

    getData() {
        return this.data;
    }

    getFormData(ruletype) {
        const configs = [];
        let hasValidationError = false;
        window.SubflowUtils.toggleValidationBanner(false);
        const isOutput = ruletype === 'output';
        const self = this;

        jQuery('.io-config-form .config-row').each(function() {
            const configEl = jQuery(this);
            const configLabelEl = configEl.find('.config-label');
            const configTypeEl = configEl.find('select.config-type');
            const configValueEl = configEl.find('.config-value');
            const configTypeSelectedEl = configTypeEl.find(':selected');
            const valueContainer = configEl.find('.config-value-container');

            const label = configLabelEl.val().trim();
            const key = configLabelEl.data('key');
            const type = configTypeSelectedEl.data('type');
            let value;

            if (isOutput) {
                // Check if this row has a subflow filter instead of text input
                const filterContainer = configEl.find('.subflow-value-filter');
                if (filterContainer.length) {
                    // Extract data from condition filter
                    try {
                        // Get cached fieldsJSON from when filter was initialized
                        const filterConfig = valueContainer.data('finalFilterConfig') || {};
                        let fieldsJSON = filterConfig.fieldsJSON;
                        
                        const filterData = filterContainer.conditionFilter({
                            'fieldsJSON': fieldsJSON,
                            'get_data': true,
                            'get_lookup_name': true,
                            'multilevel_nested_field': true
                        });
                        
                        if (filterData && filterData.length > 0) {
                            const filterItem = filterData[0];
                            
                            window.SubflowUtils.addNodesToSubflowFilter(filterItem, {
                                orchestrationFeature: self.filter.orchestration_feature
                            });
                            value = filterItem;
                        } else {
                            value = '';
                        }
                    } catch (error) {
                        console.error('Could not extract subflow filter data:', error);
                        value = '';
                    }
                }
                else if (!window.loopNodeEnabled) {
                    // Standard text input
                    value = configValueEl.val().trim();
                }
                configValueEl.removeClass('error');
            }
            configLabelEl.removeClass('error');
            configTypeEl.removeClass('error');

            if (label || type || value) {
                if (!label) {
                    configLabelEl.addClass('error');
                    hasValidationError = true;
                }
                if (!type) {
                    configTypeEl.addClass('error');
                    hasValidationError = true;
                }
                if (isOutput && !value) {
                    configValueEl.addClass('error');
                    hasValidationError = true;
                }

                if (!hasValidationError) {
                    const config = {
                        key,
                        label,
                        type: parseInt(type, 10)
                    };

                    // if the type is 6, it means it's a custom object
                    if (config.type === 6) {
                        const fsObject = configTypeSelectedEl.data('fsObject');
                        config['fs_object'] = fsObject;

                        if (isOutput) {
                            config.value = value;
                            config.value['evaluate_on'] = fsObject.value;
                            config.value['evaluate_type'] = fsObject.name;
                            config.value['label'] = valueContainer.find('.filter-selected[data-type="value"]').text();
                        }
                    }
                    else if (isOutput) {
                        if (window.loopNodeEnabled) {
                            // if it is a primitive type, then set the string value alone
                            config.value = value.value;
                        }
                        else {
                            config.value = value;
                        }
                    }

                    configs.push(config);
                }
            }
        });

        if (hasValidationError) {
            window.SubflowUtils.toggleValidationBanner(true);
            return false;
        }

        if (configs.length > this.maxRows) {
            return false;
        }

        return this._postData(configs, ruletype, isOutput);
    }

    setContextStoreData(nodeObj, store) {
        if (!this.data) return;

        const wfNode = this.data.wf_node;
        const id = 'input_data';
        const label = this.SUBFLOW_INPUT_PLACEHOLDER;
        const choices = window.SubflowUtils.createDropdownChoices(this.data, id);

        if (store) {
            store[wfNode] = {
                options: choices,
                hash: this.filter.addToHash(choices)
            };
        }

        nodeObj.push({
            id: label,
            name: label,
            label,
            multilevel: true,
            type: 'input',
            node_id: wfNode,
            choices: choices
        });
    }

    // set config in placeholder
    setPlaceholderData(placeholders, node) {
        if (!this.data) return;
        const placeholderId = 'input';

        (this.data.input_data || []).each((config) => {
            const placeholderData = SubflowUtils.constructPlaceholder(placeholderId, config, node.wf_node);
            for (let i = 0; i < placeholderData.length; i++) {
                placeholders.push(placeholderData[i]);
            }
        });
    }

    // Populate saved data into subflow filter fields
    _populateSavedData(configs) {
        configs.forEach((config, index) => {
            if (typeof config === 'object' && !jQuery.isEmptyObject(config)) {
                const configRow = jQuery(`.config-row[data-index="${index}"]`);
                if (configRow.length) {
                    window.SubflowUtils.initializeValueFieldWithData(configRow, config, '.config-value-container');
                }
            }
        });
    }
} 