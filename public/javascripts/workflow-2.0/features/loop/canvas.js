/**
 * Loop canvas handler
 * Handles switching between parent and loop workflows with canvas management
 */
'use strict';

class wfLoopCanvas {
        constructor(loop) {
            window.WorkflowUtils.defineProtectedProperty(this, 'loop', loop);
        }

        init(nodeData, specialNode) {
            const parentWorkflowNodes = window.workflowEditor.nodes || [];
            window.workflowEditor.parentWorkflowNodes = jQuery.extend(true, [], parentWorkflowNodes);

            this._parentState = {
                id: workflow_id,
                token: workflow_token,
                grid: {
                    zoom: this.loop.editor.jstage.attr('zoom-value') || 1,
                    scroll: {
                        left: this.loop.editor.jstage.scrollLeft(),
                        top: this.loop.editor.jstage.scrollTop()
                    }
                },
                eventNodeRange: this.loop.editor.wf_node_count.EVENT,
                layout: jQuery('#canvas-container').attr('data-layout-for')
            };

            if (nodeData) {
                jQuery('.workflow_close').trigger('click');
                this.loop.data['prefix'] = nodeData.data.label_id;
            }

            this.loop.editor.wfSubflowGrid = new wfSubflowGrid(this.loop.editor, {
                placeholder: true, dountil: this.loop.data.type === 'do-until'
            });

            if (this.loop.data.type === 'for-each') {
                this.fetchForEachObject(specialNode);
            } else {
                this.render();
            }
        }

        fetchForEachObject(specialNode) {
            const paths = ESM_UTILS.workspacePathArray(['admin', workflow_module+'_automators','nodes_data'], this.loop.filter);
            if (specialNode) {
                this.loop.nodeMeta.stageId = this.loop.editor.wf_node_count.EVENT;
            }
            const data = {
                'id': workflow_id,
                'wf_node': this.loop.nodeMeta.wfNode,
                'stage_id': this.loop.nodeMeta.stageId
            };

            jQuery.ajax({
                url: ItilUtil.createUrl.apply(this, paths),
                type: 'GET',
                data: data,
                success: (res) => {
                    if (res.loop.length) {
                        this.loop.nodeMeta['fields'] = res.loop[0].fields || [];
                    } else {
                         this.loop.nodeMeta['fields'] = [];
                    }
                    this.render();
                }, error: (res) => {
                    toastr.error(I18n.t('js_translations.common.something_went_wrong'));
                }
            });
        }

        render() {
            window.isLoop = true;

            const url = `${ItilUtil.createUrl.apply(this, ['ws', workflowPristineData.workspace_data.current, 'admin', workflow_module + '_automators'])}/${this.loop.data.id}`;
            this.loop.filter.service.getSubflowGrid(url, (grid) => {
                this.loop.editor.grid = {};

                let label;
                if (this.loop.data.type === 'for-each') {
                    const data = this.loop.data.config;
                    label = data.multilevel_label || data.text || '';
                } else {
                    label = I18n.t('js_translations.workflows.loop.config.do_this');
                    this.loop.data.config = grid[0].loop_data;
                }
                grid[0].label = label;

                this.loop.editor.setInitData(grid, workflow_type);
                this.loop.editor.drawNodesAndEdges();

                workflow_id = this.loop.data.id;
                this.loop.filter.service.setWorkflowId(workflow_id);
                this.loop.editor.wf_node_count.EVENT = 1;
                workflow_token = grid[0].token;
                contextNodeService.updateReaderPlaceholders(this.loop.filter.module, workflow_id, true);
                contextNodeService.populateSubflowHash();

                const stage = this.loop.editor.jstage;
                stage.attr('zoom-value', 1);
                this.loop.editor.jcanvasContainer.css('transform', 'scale(1)');
                stage.scrollLeft(0);
                stage.scrollTop(0);

                jQuery('#canvas-container').attr('data-layout-for', 'subflow').toggleClass('do-until', this.loop.data.type === 'do-until');
                jQuery('.loop-canvas-header .loop-title').text(this.loop.data.name).attr('title', this.loop.data.name);
                jQuery('.loop-canvas-header .loop-prefix').text(`${WORKFLOW_CONSTANTS.PREFIX_ID_NODE_MAP.LOOP_BLOCK}${this.loop.data.prefix}`);
                jQuery('.loop-canvas-header .loop-description').text(this.loop.data.description).attr('title', this.loop.data.description);
                jQuery('.workflow-canvas')
                    .removeClass('loop-canvas-loader')
                    .addClass('loop-canvas')
                    .toggleClass('workflow-show-page', window.loopBlocksInGracePeriod);
                if ((WORKFLOW_STATES[wfStatus] === 'active' && window.workflow_state !== 'uneditable') || window.loopBlocksInGracePeriod) {
                    jQuery(this.loop.filter.modal).addClass('uneditable');
                }
                jQuery(window).trigger('resize');
            }, { loadWorkflowFilters: false });
        }

        close() {
            jQuery('.workflow-canvas')
                .addClass('loop-canvas-loader')
                .removeClass('loop-canvas')
                .toggleClass('workflow-show-page', window.workflow_state === 'uneditable');
            if ((WORKFLOW_STATES[wfStatus] === 'active' && window.workflow_state !== 'uneditable') || window.loopBlocksInGracePeriod) {
                jQuery(this.loop.filter.modal).removeClass('uneditable');
            }

            window.isLoop = false;
            delete window.workflowEditor.parentWorkflowNodes;
            this.loop.editor.wf_node_count.EVENT = this._parentState.eventNodeRange;
            workflow_id = this._parentState.id;
            workflow_token = this._parentState.token;
            this.loop.filter.service.setWorkflowId(workflow_id);
            d3.selectAll(".node").remove();
            d3.selectAll(".link").remove();

            delete this.loop.filter.placeholders[this.loop.filter.module].loop_placeholder;
            if(this.loop.filter.module === 'ticket' && this.loop.filter.employee_onboarding_enabled){
                delete this.loop.filter.placeholders.associated_predecessor_tickets.loop_placeholder;
                delete this.loop.filter.placeholders.associated_successor_tickets.loop_placeholder;
            }
            Object.values(WORKFLOW_CONSTANTS.READER_TYPES).forEach(readerConfig => {
                delete this.loop.filter.store[readerConfig];
            });

            const url = `${ItilUtil.createUrl.apply(this, ['ws', workflowPristineData.workspace_data.current, 'admin', workflow_module + '_automators'])}/${workflow_id}`;
            this.loop.filter.service.getSubflowGrid(url, (grid) => {
                this.loop.editor.grid = {};
                this.loop.editor.setInitData(grid, workflow_type);
                this.loop.editor.drawNodesAndEdges();
                contextNodeService.updateReaderPlaceholders(this.loop.filter.module, workflow_id, true);
                jQuery('.workflow-canvas').removeClass('loop-canvas-loader');

                const stage = this.loop.editor.jstage;
                const container = this.loop.editor.jcanvasContainer;

                // Ensure transient dummy links are hidden when returning from loop canvas
                container.find(".dummy-link#new-node-edge, .dummy-link#new-node-down-edge").hide();

                stage.attr('zoom-value', this._parentState.grid.zoom);
                container.css('transform', 'scale(' + this._parentState.grid.zoom + ')');
                jQuery('#canvas-container').attr('data-layout-for', this._parentState.layout).removeClass('do-until');

                setTimeout(() => {
                    stage.scrollLeft(this._parentState.grid.scroll.left);
                    stage.scrollTop(this._parentState.grid.scroll.top);
                    // Clear saved state
                    this._parentState = null;
                    jQuery(window).trigger('resize');
                }, 50);
            });
        }
}
