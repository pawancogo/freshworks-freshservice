/**
 * wfSubflowGrid - Handles subflow visual grid layout and boundaries
 * Feature: Subflow
 * Context: Configuration
 * 
 * Purpose: Visual grid layout with UI-only nodes and boundaries
 * - Input Node: Part of actual grid (functional)
 * - Placeholder Node: UI-only (visual guide for dropping)
 * - Output Node: UI-only (visual guide for output)
 * - Vertical Lines: Visual boundaries between columns
 */
class wfSubflowGrid {
    constructor(editor, layoutConfig) {
        window.WorkflowUtils.defineProtectedProperty(this, 'editor', editor);
        this.layoutConfig = layoutConfig || { placeholder: true, output: true };
        this.uiNodes = { placeholder: null, output: null };
        this._initialize();
    }

    _initialize() {
        this._setupConstants();
        if (window.isSubflow || window.isLoop) {
            this.refreshGrid();
        }
    }

    _setupConstants() {
        this._PLACEHOLDER_ID = 'C998R1';
        this._OUTPUT_ID = 'C999R1';
    }

    // Get real nodes (excluding UI nodes)
    _getRealNodes(nodes) {
        const excludeIds = [this._PLACEHOLDER_ID, this._OUTPUT_ID];
        return window.SubflowUtils.filterNodes(nodes, excludeIds, this.editor) || [];
    }

    // Get max column from grid
    _getMaxCol() {
        return window.SubflowUtils.getMaxCol(this.editor) || 1;
    }

    // Get max row from grid
    _getMaxRow() {
        return window.SubflowUtils.getMaxRow(this.editor) || 1;
    }

    // Position UI node at specified column
    _positionUINode(node, col) {
        if (!node) return;
        
        const pos = window.SubflowUtils.getNodePosition(col) || { x: 100, y: 100 };
        node
            .style('display', 'block')
            .style('left', pos.x + 'px')
            .style('top', pos.y + 'px');
    }

    // Update vertical line heights
    _updateVerticalLineHeights() {
        const maxRow = this._getMaxRow();
        const lineHeight = window.SubflowUtils.calculateLineHeight(maxRow) || 0;
        window.SubflowUtils.updateLineHeight(this.editor.canvasContainer, lineHeight);
    }

    // Create a UI node with common attributes and configurable HTML
    _createUINode(config) {
        const canvasContainer = this.editor.canvasContainer;
        const node = canvasContainer.append('div')
            .attr('class', 'node subflow-ui-node')
            .attr('id', config.id)
            .attr('block-type', config.blockType);
        
        // Apply additional attributes if provided
        if (config.additionalAttrs) {
            const entries = Object.entries(config.additionalAttrs);
            for (const [key, value] of entries) {
                node.attr(key, value);
            }
        }
        
        // Apply styles if provided
        if (config.styles) {
            const entries = Object.entries(config.styles);
            for (const [key, value] of entries) {
                node.style(key, value);
            }
        }
        
        // Set HTML content from template
        node.html(config.template);
        
        return node;
    }

    _createUINodes() {
        this.uiNodes.placeholder = this._createUINode({
            id: this._PLACEHOLDER_ID,
            blockType: window.SUBFLOW.NODES[1],
            template: window.JST['workflow-2.0/templates/subflow/config/placeholder-node']()
        });

        if (this.layoutConfig.output) {
            this.uiNodes.output = this._createUINode({
                id: this._OUTPUT_ID,
                blockType: window.SUBFLOW.NODES[2],
                additionalAttrs: {
                    'data-wf_node': window.SUBFLOW.NODE_RANGE_ID,
                    'data-stage_id': window.SUBFLOW.NODE_RANGE_ID
                },
                template: window.JST['workflow-2.0/templates/subflow/config/output-node']()
            });
        } else if (this.layoutConfig.dountil) {
            const wfNode = window.LOOP.TYPE_CONFIG_INVERTED['do-until'];
            this.uiNodes.output = this._createUINode({
                id: this._OUTPUT_ID,
                blockType: 'CONDITION',
                additionalAttrs: {
                    'data-wf_node': wfNode,
                    'data-stage_id': wfNode,
                    'data-purpose': 'until-condition',
                    'data-mode': workflowModal.wfLoopConfig.data.config.condition && 'edit'
                },
                template: window.JST['workflow-2.0/templates/loop/config/do-until-node']({
                    condition: workflowModal.wfLoopConfig.data.config.condition
                })
            });
        }
    }

    _updatePosition() {
        if (!this.editor || !this.editor.nodes) return;
        
        this.destroy();
        this._createUINodes();
        
        const realNodes = this._getRealNodes(this.editor.nodes);
        const maxCol = this._getMaxCol();
        
        if (realNodes.length === 1) {
            // Show placeholder and output for single node
            this._positionUINode(this.uiNodes.placeholder, maxCol + 1);
            if (this.layoutConfig.output || this.layoutConfig.dountil) {
                this._positionUINode(this.uiNodes.output, maxCol + 2);
            }
        } else {
            // Hide placeholder, show output
            this.uiNodes.placeholder.style('display', 'none');
            if (this.layoutConfig.output || this.layoutConfig.dountil) {
                this._positionUINode(this.uiNodes.output, maxCol + 1);
            }
        }
        
        this._updateVerticalLineHeights();
    }

    refreshGrid() {
        this._updatePosition();
    }

    destroy() {
        if (this.uiNodes.placeholder) {
            this.uiNodes.placeholder.remove();
            this.uiNodes.placeholder = null;
        }
        if (this.uiNodes.output) {
            this.uiNodes.output.remove();
            this.uiNodes.output = null;
        }
    }
} 