/**
 * wfLoopConfig
 * Feature: Loop
 * Context: Configuration
 * 
 * Purpose:
 */
class wfLoopConfig {
    constructor(editor, filter) {
        window.WorkflowUtils.defineProtectedProperty(this, 'editor', editor);
        window.WorkflowUtils.defineProtectedProperty(this, 'filter', filter);

        this.data = {};
        this.canvas = new wfLoopCanvas(this);
        this._bindEvents();
    }

    _bindEvents() {
        var self = this;
        jQuery(document)
        .off('submit.loopConfig').on('submit.loopConfig', '.loop-config-form', function(e) {
            e.preventDefault();
            const form = jQuery(this);

            if (form.find('.workflow-config').hasClass('hide')) return;
            
            if (!form.valid()) return;

            const formData = {
                name: form.find('#loop-name').val(),
                description: form.find('#loop-description').val()
            };

            if (window.isLoop) {
                formData['node_label'] = formData.name;
                delete formData.name;

                self._updateLoop(formData);
                return;
            }

            self._createLoop(formData);
        });

        jQuery(document).on('change.loopConfig', '.type-group [name="loop-type"]', function(e) {
            self.data.type = window.LOOP.TYPE_CONFIG[this.value].name;

            jQuery('#loop-config-fields')
                .html(
                    JST[`workflow-2.0/templates/loop/config/${self.data.type}-fields`]({
                        disabledClass: ''
                    })
                );

            if (self.data.type === 'for-each') {
                jQuery('#loop-iterate-on').multistageSelect2({
                    placeholder: translate('enter_or_select_placeholder'),
                    closeOnSelect: false,
                    multiple: false,
                    allowClear: true,
                    data: self.iterateOn && self.iterateOn.src || [],
                    minimumResultsForSearch: -1,
                    formatResult: self.filter.reqOptions,
                    formatSelection: self.filter.reqOptions,
                    dropdownCssClass: 'loop-iterate-on-dropdown'
                });
            } else {
                jQuery('.loop-config-form select').select2({
                    minimumResultsForSearch: -1
                });
            }

            const configWrapper = jQuery('.loop-config-form .workflow-config');
            if (configWrapper.hasClass('hide')) {
                configWrapper.removeClass('hide');
                jQuery('.loop-config-form #workflow-footer .btn').removeClass('disabled');
            }
        });

        jQuery(document).on('change.loopConfig', '#loop-interval-count', function(e) {
            const minutesLabel = I18n.t('js_translations.workflows.loop.config.minute', { count: Number(this.value) });
            jQuery(this).next('.minutes-label').text(minutesLabel);
        });

        jQuery(document).on('click.loopConfig', '#loop-config-cancel', function(e) {
            self.editor.deleteNode(true);
        });

        jQuery(document).on('click.loopConfig', '#loop-config-continue', function(e) {
            jQuery('#workflow-modal .workflow_close').trigger('click');
            jQuery('.workflow-canvas').addClass('loop-canvas-loader');
            self.canvas.init();
        });

        jQuery(document).on('click.loopConfig', '#loop-config-done', function(e) {
            if (!window.workflowEditor.isCanvasValid()) {
                toastr.error(I18n.t('js_translations.workflows.loop.config.cant_publish_error'));
                return;
            }
            if (self.data.type === 'do-until' && !self.data.config.condition) {
                jQuery('#loop-exit-condition-prompt-trigger').trigger('click');
                return;
            }
            self.canvas.close();
        });

        jQuery(document).on('click.loopConfig', '#edit-loop-config', function(e) {
            jQuery('#C1R1 > div').trigger('click');
        });

        jQuery(document).on('click.loopConfig', '#update-loop-config', function(e) {
            jQuery('#C1R1 > div').trigger('click');
        });

        jQuery(document).on('click.modal_service', '#loop-exit-condition-prompt-cancel', function(e) {
            self.canvas.close();
        });

        jQuery(document).on('click.modal_service', '#loop-exit-condition-prompt-submit', function(e) {
            jQuery('#loop-exit-condition-prompt').modal('hide');
        });
    }

    _configModalHeader() {
        const modalTitle = jQuery(this.filter.modal_title);
        modalTitle.html(`<span class="wf-icon ficon-wf-loop_block"></span> ${I18n.t(`js_translations.workflows.loop.config.title`)}`);
    }

    _createLoop(data) {
        jQuery('.workflow-canvas').addClass('loop-canvas-loader');

        const url = ItilUtil.createUrl.apply(this, ['ws', workflowPristineData.workspace_data.current, 'admin', workflow_module + '_automators']);
        const label = data.name;
        const config = {
            loop_data: {},
            type: this.data.type
        };

        data['workflow_type'] = window.LOOP.TYPE;
        data.name = `${workflow_id} - ${this.filter.wf_node_id}`;
        if (workflow_module === 'task') {
            data.task_parent_id = window.moduleIdMap[window.task_parent_module];
        }

        if (this.data.type === 'for-each') {
            const iterateOnVal = jQuery('#loop-iterate-on').select2('data');
            if (iterateOnVal.parent_type === 'sr_lookup_fields') {
                config.loop_data = iterateOnVal;
            } else {
                const evaluateOn = this.iterateOn.evaluateOn.get(iterateOnVal.id);
                config.loop_data = Object.assign({}, evaluateOn.parent, evaluateOn.child[iterateOnVal.value]);
            }
        } else {
            const interval = Number(jQuery('#loop-interval-count').val());
            const attempts = Number(jQuery('#loop-attempts-count').val());
            config.loop_data = {
                interval,
                attempts
            };
        }

        jQuery.ajax({
            url,
            type: 'POST',
            dataType: 'JSON',
            data,
            success: (res) => {
                if (res.status) {
                    this.data = res.item;
                    this.data.name = label;
                    this.data['config'] = config.loop_data;
                    this.data.type = config.type;
                    delete config.type;
                    this.token = res.token;
                    this._saveLoopNode(config);
                } else {
                    toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                    jQuery('.workflow-canvas').removeClass('loop-canvas-loader');
                }
            },
            error: function(err) {
                toastr.error(err.errors);
                jQuery('.workflow-canvas').removeClass('loop-canvas-loader');
            }
        });
    }

    _updateLoop(data) {
        const url = ItilUtil.createUrl.apply(this, ['ws', workflowPristineData.workspace_data.current, 'admin', workflow_module + '_automators', workflow_id]);
        data['token'] = workflow_token;

        jQuery.ajax({
            url,
            type: 'PUT',
            dataType: 'JSON',
            data,
            success: (res) => {
                if (res.status) {
                    workflow_token = res.token;
                    this.filter.service.setWorkflowId(workflow_id);
                    toastr.success(I18n.t('js_translations.workflow_lookup.saved_successfully', { value: data.node_label }));
                    this.data.name = data.node_label;
                    this.data.description = data.description;
                    jQuery('.loop-canvas-header .loop-title').text(this.data.name).attr('title', this.data.name);
                    jQuery('.loop-canvas-header .loop-description').text(this.data.description).attr('title', this.data.description);
                    jQuery('#workflow-modal .workflow_close').trigger('click');
                } else if (res.loop_update_disabled) {
                    toastr.error(res.errors);
                } else {
                    toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                }
            },
            error: function(err) {
                toastr.error(err.errors);
            }
        });
    }

    _saveLoopNode(config) {
        const label = this.data.name;
        const nodeData = {
            wf_node: window.LOOP.TYPE_CONFIG_INVERTED[this.data.type],
            c: 1,
            r: 1,
            token: this.token,
            data: JSON.stringify(config)
        };
        this.filter.service.setWorkflowId(this.data.id);
        this.filter.service.createSubflowNode(nodeData, this.filter.grid_id, (res) => {
            jQuery('#workflow-label').val(label);
            this.filter.service.setWorkflowId(workflow_id);
            jQuery('.loop-config-form')
                .removeClass('loop-config-form')
                .find('#workflow-submit').trigger('click');
        }, 'init-loop-canvas');
    }

    renderDeleteModal() {
        const modal = jQuery(this.filter.modal);
        const modalTitle = jQuery(this.filter.modal_title);
        modalTitle.html(`<span class="wf-icon ficon-wf-loop_block"></span> ${I18n.t('js_translations.workflows.loop.config.delete_loop')}`);
        jQuery(this.filter.modal_body).html(JST['workflow-2.0/templates/loop/config/deleted']({}));
        modal.attr('data-node', this.filter.ruletype);
        modal.modal('show');
    }

    renderModal() {
        if(!window.loopBlocksFeatureEnabled){
            this.renderDeleteModal();
            return;
        }
        const node = WF_UTILS.findNode('id', this.filter.grid_id);
        const nodeEl = jQuery(`#${this.filter.grid_id}`);
        let mode = 'create';

        if (node.subflow_id) {
            this.data = {
                id: node.subflow_id,
                name: node.label,
                description: node.subflow_description,
                config: node.loop_data,
                type: window.LOOP.TYPE_CONFIG[node.node_id].name
            };
            mode = 'edit';
            this.data['prefix'] = node.label_id;
            this.editor.movingNodes = {};
        }

        if (window.isLoop) {
            mode = 'loop';
        }

        if (node.is_new == true) {
            this.data = {};
        }

        const modal = jQuery(this.filter.modal);
        const modalBody = jQuery(this.filter.modal_body);
        const ruletype = this.filter.ruletype;
        const config = this.data.loop_data;

        this._configModalHeader();
        this._configPlaceholders(nodeEl, mode);

        modalBody.html(JST['workflow-2.0/templates/loop/config/config']({
            config: window.LOOP.TYPE_CONFIG,
            name: this.data.name,
            description: this.data.description,
            type: this.data.type,
            mode
        }));
        modal.attr('data-node', ruletype);
        modal.modal('show');
        
        this._initializeSelect2(mode);

        this.nodeMeta = {
            wfNode: nodeEl.attr('data-wf_node'),
            stageId: nodeEl.attr('data-stage_id')
        }
    }

    _configPlaceholders(node, mode) {
        if (mode === 'create') {
            const srCustomFields = JST[this.filter.templatepath['custom_fields']]({ placeholders: this.filter.placeholders[this.filter.module], context: this.filter });
            jQuery('.wf-sr-fields').remove();
            jQuery('.workflow-modal').prepend(srCustomFields);
        }

        this.previousNodes = {
            reader: [],
            orchestration: [],
            parser: [],
            webrequest: [],
            expression: [],
            subflow: []
        };

        const currentNode = this.editor.grid[node.attr('id')];
        const prevNode = this.editor.grid[currentNode.prev_connected_id];
        const stageID = (prevNode && prevNode.type == 'approval') ? Number(node.data('stage_id')) + 1 : node.data('stage_id');

        contextNodeService.displayStageLevelReaders(stageID, this.filter.module, node);
        if (WF_UTILS.findNode('block_type', 'PARSER')) {
            var parser_items = contextNodeService.dropdownItems.call(this.filter, stageID, this.filter.module, node, 'parser');
            this.filter.store.multilevel_conditions = this.filter.store.multilevel_conditions.concat(parser_items);
        }

        const nodeTypes =  [
            "orchestration",
            "parser",
            "webrequest",
            "expression",
            "subflow"
        ];
        let prevNodeIDs = [];
        nodeTypes.forEach(nodeType => {
            prevNodeIDs = []
            contextNodeService.getPreviousNode(prevNode, stageID, prevNodeIDs, nodeType.toUpperCase());
            this.previousNodes[nodeType] = _.filter(workflowEditor.nodes, function(node) {
                return _.contains(prevNodeIDs, node.wf_node);
            }).map(function(node) {
                if (nodeType === 'orchestration') {
                    var outputKeys = {};
                    var cachedApp = _.find(workflowModal.orch_apps, function(app) { return app.name === node.app_name; });
                    var action = cachedApp ? cachedApp["actions"][node.actionType] : null;
                    if (action && action.response && action.response.properties && action.response.properties.output && action.response.properties.output.properties) {
                        var outputParams = action.response.properties.output.properties;
                        contextNodeService.getOutputParams(outputParams, outputKeys, "");
                    }
                    return jQuery.extend(true, {}, node, { output: outputKeys });
                }
                return node;
            });
        });

        this.filter.store.multilevel_conditions = jQuery.merge(FilterMethods.constructMultilevelConditions.call(this.filter), this.filter.store.multilevel_conditions);
        this._configData(mode);
    }

    _configData(mode) {
        if (mode !== 'create') {
            this.iterateOn = {};
            return;
        }

        const associaton = workflowPristineData.loop_data;
        let options = [];
        let option, parent, child, nodeId;

        // Initialize parent lookup map
        this.iterateOn = {
            evaluateOn: new Map()
        };

        workflowModal.store.multilevel_conditions.forEach(condition => {
            switch(true) {
                case (condition.name === workflow_module):
                    // Unsupported modules check, as they don't have multiselect fields
                    if (['problem', 'release', 'task'].includes(workflow_module)) {
                        break;
                    }

                    // TODO: parent_type and multilevel_key are derived from language-dependent labels, with no dedicated backend mapping.
                    const fieldConfig = window.LOOP.FIELD_CONFIG_MAPPING[workflow_module] || {};
                    
                    parent = {
                        evaluate_on: condition.name,
                        multilevel_key: fieldConfig.multilevelKey || "",
                        parent_type:  fieldConfig.parentType || "",
                    };
                    child = {};

                    option = {
                        id: condition.label,
                        name: condition.label,
                        type: 'multilevel',
                        css: 'multilevel',
                        fields: []
                    };

                    option.fields = condition.choices.options.filter(option => {
                        return ["custom_multi_select_dropdown", "custom_lookup_bigint", "custom_multi_lookup"].includes(option.field_type);
                    }).map(option => {
                        child[option.field_name] = {
                            name: option.field_name,
                            multilevel_label: `${condition.label}.${option.value}`,
                            field_type: option.field_type
                        };
                        return {
                            name: option.field_name,
                            value: option.value,
                            visible: true
                        }
                    });

                    this.iterateOn.evaluateOn.set(condition.label, { parent, child });
                    break;
                    
                case (condition.type === 'reader'):
                    nodeId = String(condition.node_id);
                    parent = {
                        evaluate_on: nodeId,
                        multilevel_key: condition.label,
                        parent_value: nodeId,
                        parent_type: condition.type
                    };
                    child = {};

                    option = {
                        id: condition.name,
                        name: condition.name,
                        type: 'multilevel',
                        css: 'multilevel',
                        fields: []
                    };

                    option.fields = condition.choices.filter(choice => {
                        return choice.visible && choice.id === 'bo_records';
                    }).map(option => {
                        child[option.name] = {
                            name: 'bo_records_data',
                            multilevel_label: `${condition.label}.${option.value}`
                        };
                        return {
                            name: option.name,
                            value: option.value,
                            visible: true
                        }
                    });

                    this.iterateOn.evaluateOn.set(condition.name, { parent, child });
                    break;
                    
                case (condition.type === 'parser'):
                    nodeId = String(condition.node_id);
                    parent = {
                        evaluate_on: nodeId,
                        multilevel_key: condition.label,
                        parent_value: nodeId,
                        parent_type: condition.type
                    };
                    child = {};

                    option = {
                        id: condition.name,
                        name: condition.name,
                        type: 'multilevel',
                        css: 'multilevel',
                        type: 'parser',
                        fields: []
                    };

                    option.fields = condition.choices.map(option => {
                        if ((option.type || '').includes('array')) {
                            child[option.name] = {
                                name: option.name,
                                multilevel_label: `${condition.label}.${option.name}`
                            };
                        } else {
                            option['disabled'] = true;    
                        }

                        option['visible'] = true;
                        return option;
                    });

                    this.iterateOn.evaluateOn.set(condition.name, { parent, child });
                    break;

                default:
                    option = null;
            }

            if (option) {
                options.push(option);
            }
        });

        if (workflow_module === 'ticket' && this.filter.showLocalActions() && !isMspModule) {
            const name = I18n.t('js_translations.workflow_lookup.sr_fields');
            option = {
                id: name,
                name: name,
                text: name,
                type: 'serviceItemLookup',
                css: 'serviceItemLookup multilevel-option',
                group: 'serviceItemLookup'
            };
            options.push(option);
        }

        const associatedData = workflowPristineData.loop_data.associated_entities[workflow_module];
        if (associatedData) {
            option = {
                id: 'Associated Entities',
                name: I18n.t('js_translations.workflows.loop.config.associated_entities'),
                type: 'multilevel',
                css: 'multilevel',
                fields: []
            };

            parent = {
                evaluate_on: workflow_module,
                parent_type: workflow_module
            };
            child = {};

            const multilevelKey = workflow_module[0].toUpperCase() + workflow_module.slice(1);
            option.fields = Object.entries(associatedData).map(([name, label]) => {
                child[name] = {
                    name,
                    multilevel_key: multilevelKey,
                    multilevel_label: "",
                    text: `${I18n.t('js_translations.workflows.loop.config.associated_entities')}.${label}`,
                };
                return {
                    name,
                    value: label,
                    visible: true
                }
            });
            options.push(option);

            this.iterateOn.evaluateOn.set('Associated Entities', { parent, child });
        }
        
        this.iterateOn['src'] = options;
    }

    _initializeSelect2(mode) {
        setTimeout(() => {
            if (this.data.type === 'for-each') {
                jQuery('#loop-iterate-on').multistageSelect2({
                    placeholder: translate('enter_or_select_placeholder'),
                    closeOnSelect: false,
                    multiple: false,
                    allowClear: true,
                    data: this.iterateOn && this.iterateOn.src || [],
                    minimumResultsForSearch: -1,
                    formatResult: this.filter.reqOptions,
                    formatSelection: this.filter.reqOptions,
                    dropdownCssClass: 'loop-iterate-on-dropdown'
                });
                if (mode !== 'create') {
                    const data = this.data.config;
                    const text = data.multilevel_label || data.text || '';
                    jQuery('#loop-iterate-on')
                            .select2('data', { text })
                            .val(text);
                }
            } else {
                jQuery('.loop-config-form select').select2({
                    minimumResultsForSearch: -1
                });
                if (mode !== 'create') {
                    jQuery('#loop-interval-count').select2('val', this.data.config.interval).trigger('change');
                    jQuery('#loop-attempts-count').select2('val', this.data.config.attempts);
                }
            }
        }, 200);
    }

    saveUntilCondition(data) {
        const nodeData = {
            wf_node: window.LOOP.TYPE_CONFIG_INVERTED[this.data.type],
            c: 1,
            r: 1,
            token: workflow_token,
            data: JSON.stringify({
                loop_data: {
                    interval: this.data.config.interval,
                    attempts: this.data.config.attempts,
                    condition: {
                        data: JSON.parse(data.data),
                        label: data.label
                    }
                }
            })
        };
        this.filter.service.createSubflowNode(nodeData, this.filter.grid_id, (res, token) => {
            workflow_token = token;
            this.data.config = res.loop_data;
            jQuery('#workflow-modal .workflow_close').trigger('click');
            this.editor.wfSubflowGrid.refreshGrid();
        }, 'init-loop-canvas');
    }

    setData(data) {
        this.data = data;
    }

    getData() {
        return this.data;
    }

    getSubflowId() {
        return this.data.id;
    }
}
