window.NodeLimitsUtil = (function() {
    'use strict';

    const LIMITS = {
        branch: {
            TIMER: { 
                limit: WORKFLOW_CONSTANTS.TIMERNODE.branch_limit,
                errorKey: 'timer_branch_limit_error'
            },
            LOOP_BLOCK: {
                limit: window.LOOP.BRANCH_LIMIT,
                errorKey: 'js_translations.workflows.loop.error.branch_limit'
            }
        },
        total: {
            SUBFLOW: {
                node: { limit: window.subflowNodeLimit, errorKey: 'js_translations.workflows.subflows.error.nodes_limit' },
                grid: { limit: window.subflowGridNodeLimit, errorKey: 'js_translations.workflows.subflows.error.grid_node_limit', condition: 'isSubflow' }
            },
            FOR_LOOP: {
                grid: { limit: window.loopGridNodeLimit, errorKey: 'js_translations.workflows.loop.error.grid_node_limit' }
            },
            DO_WHILE_LOOP: {
                grid: { limit: window.loopGridNodeLimit, errorKey: 'js_translations.workflows.loop.error.grid_node_limit' }
            }
        }
    };

    const _filterNodesByType = (nodeIDs, blockType) => {
        const range = WORKFLOW_CONSTANTS.NODE_RANGE_MAP && WORKFLOW_CONSTANTS.NODE_RANGE_MAP[blockType.toLowerCase()];
        return range ? nodeIDs.filter(id => id > range[0] && id <= range[1]) : nodeIDs;
    };

    const _collectPrevNodes = (editor, currentNode, nodeIDs = []) => {
        if (!currentNode) return nodeIDs;
        nodeIDs.push(currentNode.wf_node);
        return _collectPrevNodes(editor, editor.grid[currentNode.prev_connected_id], nodeIDs);
    };

    const _getAllBranches = (editor) => {
        return editor.nodes
            .filter(node => node.id && !node.target)
            .map(leafNode => _collectPrevNodes(editor, editor.grid[leafNode.id]));
    };

    const _showError = (errorKey, editor, limit) => {
        try {
            const message = errorKey.includes('js_translations.') 
                ? I18n.t(errorKey, { limit: limit })
                : (translate(errorKey) || errorKey);
            toastr.error(message);
        } catch (e) {
            toastr.error(errorKey);
        }
        editor.resetDragState();
    };

    const isBranchLimitReached = (blockType, editor) => {
        const config = LIMITS.branch[blockType];
        if (!config || editor.nodes.length <= config.limit) return false;

        const hoveredNode = editor.current_hovered_node;

        if (!hoveredNode.target) {
            const nodeIDs = _collectPrevNodes(editor, editor.grid[hoveredNode.id]);
            const typeNodes = _filterNodesByType(nodeIDs, blockType);
            
            if (typeNodes.length === config.limit) {
                _showError(config.errorKey, editor, config.limit);
                return true;
            }
            return false;
        }

        const connectedTarget = parseInt(editor.parent_ele.attr('target'));
        const branches = _getAllBranches(editor);

        const limitReached = branches.some(branch => {
            if (branch.includes(hoveredNode.wf_node) && branch.includes(connectedTarget)) {
                return _filterNodesByType(branch, blockType).length === config.limit;
            }
            return false;
        });

        if (limitReached) _showError(config.errorKey, editor, config.limit);
        return limitReached;
    };

    const _subflowNodeLimit = () => {
        // Subflow node in parent workflow or in Loop canvas
        if (window.isLoop) {
            return { limit: window.LOOP.SUBFLOWS_LIMIT, errorKey: 'js_translations.workflows.loop.error.subflow_nodes_limit' };
        }
        return { limit: window.subflowNodeLimit, errorKey: 'js_translations.workflows.subflows.error.nodes_limit' };
    };

    const _contextGrid = () => {
        if (window.isSubflow) {
            return LIMITS.total.SUBFLOW.grid;
        }
        if (window.isLoop) {
            if (workflowModal.wfLoopConfig.data.type === 'for-each') {
                return LIMITS.total.FOR_LOOP.grid;
            }
            return LIMITS.total.DO_WHILE_LOOP.grid;
        }
        return null; // outside subflow/loop
    };

    const isNodeLimitReached = (blockType, editor) => {
        const config = LIMITS.total[blockType];

        // Node-only path when type config exists
        if (config) {
            let node = config.node;
            if (blockType === 'SUBFLOW') {
                node = _subflowNodeLimit();
            }

            if (node) {
                const count = editor.nodes.filter(n => n.block_type === blockType).length;
                if (count >= node.limit) {
                    _showError(node.errorKey, editor, node.limit);
                    return true;
                }
            }
            return false;
        }

        // Grid-only path by context
        const grid = _contextGrid();
        if (!grid) return false; // outside subflow/loop

        if (grid.condition && !window[grid.condition]) return false;
        if ((editor.renderingNodes.length - 1) >= grid.limit) {
            _showError(grid.errorKey, editor, grid.limit);
            return true;
        }
        return false;
    };

    return {
        isBranchLimitReached,
        isNodeLimitReached
    };
})();
