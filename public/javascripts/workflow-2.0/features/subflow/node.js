/**
 * wfSubflowNode - Handles subflow as a node in parent workflow
 * Feature: Subflow
 * Context: Node Integration
 * 
 * Purpose: 
 * - Opens node detail modal with 3 tabs (Preview, Input, Output)
 * - Handles async data loading for grid and IO configuration
 * - Manages node-specific input/output mapping
 * - Handles form submission and data updates
 * - Manages subflow selection and preview functionality
 */
class wfSubflowNode {
    constructor(editor, filter) {
        window.WorkflowUtils.defineProtectedProperty(this, 'editor', editor);
        window.WorkflowUtils.defineProtectedProperty(this, 'filter', filter);

        this.currentSubflowId = null;
        this.processMapping = false;

        // XHR references for abort handling
        this.subflowXHR = null;
        this.ioConfigXHR = null;
        this.nodeDataXHR = null;

        // preview canvas instance
        this.previewCanvas = editor.subflowPreview;
        this.previewCanvas.common_params = editor.common_params;
        delete editor.subflowPreview;

        this._bindEvents();
    }

    _bindEvents() {
        const self = this;
        jQuery(document).off('subflow');
        jQuery(document).on('click.subflow', '#select-subflow-modal-submit', function(e) {
            e.preventDefault();

            const btn = jQuery(this);
            btn.addClass('disabled');

            self.currentSubflowId = jQuery('#select-subflow').val();

            if (self.currentSubflowId) {
                btn.removeClass('disabled');
                btn.closest('.modal').modal('hide');
                self._renderModal();
            } else {
                btn.removeClass('disabled');
            }
        });

        jQuery(document).on('click.subflow', '#select-subflow-modal-cancel, #subflow-preview-modal-cancel', function(e) {
            self.editor.deleteNode(true);
        });
    }

    _configModalHeader(subflow) {
        const modalTitle = jQuery(this.filter.modal_title);
        const text = `${I18n.t('js_translations.workflows.subflows.name')}: ${subflow.name}`;
        modalTitle.empty();
        const icon = jQuery('<span>').addClass('wf-icon ficon-wf-subflow');
        const title = jQuery('<span>')
            .addClass('modal-title-text ellipsis tooltip')
            .attr('title', subflow.name)
            .text(' ' + text);
        modalTitle.append(icon, title);
    }

    _renderIOMapping(config) {
        const inputMappingHtml = JST['workflow-2.0/templates/subflow/node/io-config-mapping']({
            configs: config.input_data, isOutput: false, ruletype: 'input'
        });

        const outputMappingHtml = JST['workflow-2.0/templates/subflow/node/io-config-mapping']({
            configs: config.output_data, isOutput: true, ruletype: 'output'
        });

        jQuery('#input-tab').html(inputMappingHtml);
        jQuery('#output-tab').html(outputMappingHtml);
    }

    _fetchIOConfig() {
        const self = this;
        const meta = self.editor.subflowsMeta[self.currentSubflowId];
        const callback = (target, prepopulate, data) => {
            const mergedMap = {};
            for (let i = 0; i < (data.item.data.mappings || []).length; i++) {
                const mapping = data.item.data.mappings[i];
                mergedMap[mapping.key] = mapping.value;
            }

            const config = meta.config;
            for (var j = 0; j < (config.input_data || []).length; j++) {
                config.input_data[j].value = mergedMap[config.input_data[j].key] || '';
            }
            self._renderIOMapping(config);
            
            if (!window.loopNodeEnabled) return;
            // Populate saved data for input mappings if they contain filter objects
            setTimeout(() => {
                self._populateSavedMappingData(config.input_data);
            }, 0); // Wait for modal to fully render
        };

        // Make the second API call for subflow details
        this.ioConfigXHR = jQuery.ajax({
            url: meta.url + `/node_info?wf_node=${window.SUBFLOW.NODE_RANGE_ID}`,
            type: 'GET',
            dataType: 'JSON',
            success: function(res) {
                meta['config'] = res.item;

                const nodeEl = jQuery('#canvas-container .node.open');
                if (nodeEl.attr('data-source-wf_node')) {
                    nodeEl[0].removeAttribute('data-source-wf_node');
                    self.processMapping = false;
                }

                if (self.processMapping) {
                    self.nodeDataXHR = self.filter.service.getNode(nodeEl.find('div'), callback);
                } else {
                    let editorNode = WF_UTILS.findNode('wf_node', nodeEl.wf_node);
                    editorNode['output_data'] = res.item.output_data;
                    editorNode['subflow_id'] = self.currentSubflowId;

                    self._renderIOMapping(meta['config']);
                }
            },
            error: function(err) {
                toastr.error(err.errors);
            }
        });
    }

    _fetchSubflow() {
        // the reason for the delay is to load the grid data async,
        // otherwise this call stalls the other API calls as well
        setTimeout(() => {
            const subflowId = this.currentSubflowId;
            const url = this.editor.subflowsMeta[subflowId].url;
            this.subflowXHR = this.filter.service.getSubflowGrid(url, (grid) => {
                if (subflowId !== this.currentSubflowId) return;
                this._renderPreview(grid);
            }, { loadWorkflowFilters: false });
        }, 100);
    }

    _renderPreview(grid) {
        this.previewCanvas.canvasContainer = d3.select("#subflow-canvas");
        this.previewCanvas.jcanvasContainer = jQuery("#subflow-canvas").addClass('loaded').empty();
        this.previewCanvas.jstage = jQuery(".subflow-stage");
        this.previewCanvas.grid = {};

        this.previewCanvas.addExtraNodes(workflow_type);
        grid[0].visible = 0; // set subflow input node visible state to false
        this.previewCanvas.setInitData(grid, workflow_type);
        this.previewCanvas.drawNodesAndEdges(true);
    }

    _configPlaceholders(node) {
        // Remove existing SR custom fields section if any, and re-render
        jQuery('#wf-sr-fields').remove();
        const srCustomFields = JST[this.filter.templatepath['custom_fields']]({ placeholders: this.filter.placeholders[this.filter.module], context: this.filter });
        jQuery('.workflow-modal').prepend(srCustomFields);

        const currentNode = this.editor.grid[node.attr('id')];
        const prevNode = this.editor.grid[currentNode.prev_connected_id];
        const stageID = (prevNode && prevNode.type == 'approval') ? Number(node.data('stage_id')) + 1 : node.data('stage_id');

        contextNodeService.displayStageLevelReaders(stageID, this.filter.module, node);

        if(WF_UTILS.findNode('block_type', 'ORCHESTRATION')) {
            this.filter.fetchNodeItemsForEachStage('orchestration', stageID, this.filter, prevNode, node);
        }

        if (WF_UTILS.findNode('block_type', 'PARSER')) {
            contextNodeService.contextPlaceholders(stageID, this.filter.module, prevNode, 'parser');
            var parser_items = contextNodeService.dropdownItems.call(this.filter, stageID, this.filter.module, node, 'parser');
            this.filter.store.multilevel_conditions = this.filter.store.multilevel_conditions.concat(parser_items);
            this.filter.store.multilevel_conditions_date = this.filter.store.multilevel_conditions_date.concat(parser_items);
        }

        if (WF_UTILS.findNode('block_type', 'WEBREQUEST')) {
            contextNodeService.contextPlaceholders(stageID, this.filter.module, prevNode, 'webrequest');
            var webrequest_details = contextNodeService.dropdownItems.call(this.filter, stageID, this.filter.module, node, 'webrequest');
            this.filter.store.multilevel_conditions = this.filter.store.multilevel_conditions.concat(webrequest_details);
            this.filter.store.multilevel_conditions_date = this.filter.store.multilevel_conditions_date.concat(webrequest_details);
        }

        if (WF_UTILS.findNode('block_type', 'EXPRESSION')) {
            this.filter.fetchNodeItemsForEachStage('expression', stageID, this.filter, prevNode, node);
        }

        if (WF_UTILS.findNode('block_type', window.SUBFLOW.NODE_TYPE)) {
            this.filter.fetchNodeItemsForEachStage('subflow', stageID, this.filter, prevNode, node);
        }

        this.filter.store.multilevel_conditions = jQuery.merge(FilterMethods.constructMultilevelConditions.call(this.filter), this.filter.store.multilevel_conditions);
        this.filter.store.multilevel_conditions_date = jQuery.merge(FilterMethods.constructMultilevelConditionsForDateFields.call(this.filter), this.filter.store.multilevel_conditions_date);
        WF_UTILS.refreshPlaceholders(this.filter);
    }

    _renderDeleteModal(mode, node) {
        this.filter.grid_id = node.attr('id');
        this.filter.hasEditAccessForUsedPrivatePlaceholderInNode = this.filter.hasPrivateFieldEditAccess();
        const modalTitle = jQuery(this.filter.modal_title);
        modalTitle.html(`<span class="wf-icon ficon-wf-subflow"></span> ${I18n.t('js_translations.workflows.subflows.name')}: ${I18n.t('js_translations.workflows.subflows.deleted_subflow')}`);

        const modal = jQuery(this.filter.modal);
        const modalBody = jQuery(this.filter.modal_body);

        modalBody.html(JST['workflow-2.0/templates/subflow/node/deleted']({
            isEdit: mode === 'edit'
        }));

        modal.attr('data-node', 'subflow');
        modal.modal('show');
    }

    _renderModal(mode, node) {
        node = node || jQuery('#canvas-container .node.open');
        this.processMapping = node.attr('data-new') != 'true';
        this.filter.ruletype = node.attr('block-type').toLowerCase();
        this.filter.grid_id = node.attr('id');
        this.filter.label_id = node.attr('data-label_id') || 1 ;
        this.filter.hasEditAccessForUsedPrivatePlaceholderInNode = this.filter.hasPrivateFieldEditAccess();

        const subflow = this.editor.subflowsMeta[this.currentSubflowId];
        this._configModalHeader(subflow);

        const modal = jQuery(this.filter.modal);
        const modalBody = jQuery(this.filter.modal_body);

        modalBody.html(JST['workflow-2.0/templates/subflow/node/preview']({
            label: subflow.name,
            desc: subflow.description,
            isEdit: mode === 'edit'
        }));
        modal.attr('data-node', 'subflow');
        modal.modal('show');

        modal.on('hide', () => {
            // Abort any ongoing XHR calls when modal is closed
            if (this.subflowXHR) this.subflowXHR.abort();
            if (this.ioConfigXHR) this.ioConfigXHR.abort();
            if (this.nodeDataXHR) this.nodeDataXHR.abort();
        });

        if (mode === 'edit') {
            this.editor.movingNodes = {};
        }
        this._configPlaceholders(node);
        this._fetchIOConfig();
        this._fetchSubflow();
    }

    initSubflowSelection() {
        jQuery('#select-subflow-modal-trigger').trigger('click');
    }

    showDetail(node) {
        let wfNode = node.attr('data-wf_node');
        let mode = 'edit';

        // clone src click flow
        if (node.hasClass('copy-source-node')) {
            node.removeClass('copy-source-node');
            const nodeCopy = jQuery('.copy-target-node');
            nodeCopy.attr('data-source-wf_node', wfNode);
            return nodeCopy.find('.node-text').click();

        // clone node insert flow
        } else if (node.hasClass('copy-target-node')) {
            node.removeClass('copy-target-node');
            wfNode = node.attr('data-source-wf_node');
            mode = 'clone';
        }
        const nodeObj = WF_UTILS.findNode('wf_node', wfNode);
        this.currentSubflowId = nodeObj.subflow_id;

        var subflow = this.editor.subflowsMeta[this.currentSubflowId];
        if (subflow === undefined) {
            this._renderDeleteModal(mode, node);
            return;
        }
        this._renderModal(mode, node);
    }

    getSubflowId() {
        return this.currentSubflowId;
    }

    getFormData() {
        let data = [];
        let hasValidationError = false;
        window.SubflowUtils.toggleValidationBanner(false);

        jQuery('.io-config-form.mapping-form[data-for="input"] .config-row').each(function() {
            const row = jQuery(this);
            const valueEl = row.find('[name="value"]');
            let value;

            // Check if this row has a subflow filter instead of text input
            const filterContainer = row.find('.subflow-value-filter');
            if (filterContainer.length) {
                try {
                    const valueContainer = row.find('.config-value-container');
                    const filterConfig = valueContainer.data('finalFilterConfig') || {};
                    let fieldsJSON = filterConfig.fieldsJSON;

                    const typeContainer = row.find('.config-type-container');
                    const type = typeContainer.data('type');
                    const fsObject = typeContainer.data('fsObject');
                    
                    const filterData = filterContainer.conditionFilter({
                        'fieldsJSON': fieldsJSON,
                        'get_data': true,
                        'get_lookup_name': true,
                        'multilevel_nested_field': true
                    });
                    
                    if (filterData && filterData.length > 0) {
                        const filterItem = filterData[0];
                        
                        window.SubflowUtils.addNodesToSubflowFilter(filterItem);

                        if (type == 6) {
                            value = filterItem;
                            value['evaluate_on'] = fsObject.value;
                            value['evaluate_type'] = fsObject.name;
                            value['label'] = valueContainer.find('.filter-selected[data-type="value"]').text();
                        }
                        else {
                            value = filterItem.value;
                        }
                    }
                } catch (error) {
                    console.error('Could not extract subflow node filter data:', error);
                    value = '';
                }
            }
             else if (!window.loopNodeEnabled) {
                value = valueEl.val().trim();
            }
            valueEl.removeClass('error');

            // Check if we have a valid value (string or object with value property)
            const hasValidValue = value && (
                (typeof value === 'string' && value.trim()) ||
                (typeof value === 'object' && value.value && value.value.trim())
            );

            if (hasValidValue) {
                const key = row.find('[name="key"]').val().trim();
                data.push({ key, value });
            } else {
                valueEl.addClass('error');
                hasValidationError = true;
            }
        });

        if (hasValidationError) {
            window.SubflowUtils.toggleValidationBanner(true);
            return false;
        }

        return data;
    }

    setContextStoreData(nodeObj, nodeIDs, currentNodeType) {
        let subflowNodes;

        if (currentNodeType === 'do-until') {
            subflowNodes = this.editor.nodes.filter(item => item.block_type === 'SUBFLOW');
        } else {
            subflowNodes = this.editor.nodes.filter(item => nodeIDs.includes(item.wf_node));
        }

        if (window.isLoop) {
            if ((workflowModal.wfLoopConfig.previousNodes.subflow || []).length) {
                subflowNodes = workflowModal.wfLoopConfig.previousNodes.subflow.concat(subflowNodes);
            }
        }

        for (let i = 0; i < subflowNodes.length; i++) {
            const subflowNode = subflowNodes[i];
            const choices = window.SubflowUtils.createDropdownChoices(subflowNode, 'output_data');

            const subflowPrefix = WF_UTILS.getPrefixLabel(subflowNode.block_type, subflowNode.label_id);
            const subflowLabel = subflowPrefix + ' - ' + subflowNode.label;
            const wfNode = subflowNode.wf_node;

            nodeObj.push({
                id: subflowPrefix,
                name: subflowPrefix,
                label: subflowLabel,
                multilevel: true,
                node_id: wfNode,
                choices: choices
            });
        }
    }

    // Populate saved data into subflow mapping fields (same pattern as subflow config)
    _populateSavedMappingData(inputData) {
        inputData.forEach((mapping, index) => {
            const mappingRow = jQuery(`.io-config-form.mapping-form[data-for="input"] .config-row[data-index="${index}"]`);
            if (mappingRow.length && mapping.value) {
                window.SubflowUtils.initializeValueFieldWithData(mappingRow, mapping, '.config-value-container');
            }
        });
    }

    setPlaceholderData(placeholders, node, labelID) {
        placeholders[4] = {nested: []};

        (node.output_data || []).each((config) => {
            const placeholderData = SubflowUtils.constructPlaceholder(labelID, config, node.wf_node);
            for (let i = 0; i < placeholderData.length; i++) {
                placeholders[4]["nested"].push(placeholderData[i]);
            }
        });
    }
} 