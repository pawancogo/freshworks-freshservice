window.NodeUtils = (function() {
    'use strict';

    const createScheduleConditionNode = () => ({
        x: 386, y: 100, c: 2, r: 1,
        block_type: 'CONDITION',
        target: null, 
        is_schedule_condition: true,
        has_connection: 0,
        is_new: true
    });

    const _NODE_CONFIG = {
        event: {
            setup: workflow_type => [{
                x: window.GRID.BASE_X, y: window.GRID.BASE_Y, c: 1, r: 1,
                block_type: workflow_type.toUpperCase(),
                has_connection: 0,
                is_new: true
            }]
        },
        schedule: {
            setup: workflow_type => {
                const primaryNode = {
                    x: window.GRID.BASE_X, y: window.GRID.BASE_Y, c: 1, r: 1,
                    block_type: workflow_type.toUpperCase(),
                    has_connection: 0,
                    is_new: true
                };
                const mandatoryConditionNode = createScheduleConditionNode();
                primaryNode.target = 'C2R1';
                return [primaryNode, mandatoryConditionNode];
            }
        },
        subflow: {
            setup: workflow_type => {
                const primaryNode = {
                    x: window.GRID.BASE_X, y: window.GRID.BASE_Y, c: 1, r: 1,
                    block_type: window.SUBFLOW.NODES[0],
                    has_connection: 0,
                    is_new: true
                };
                return [primaryNode];
            }
        }
    };

    const setupWorkflowNodes = workflow_type => {
        const config = _NODE_CONFIG[workflow_type];
        return config.setup(workflow_type);
    };

    const updateSubflowNodeType = nodes => {
        if (nodes[0].block_type === window.SUBFLOW.DB_NAME) {
            nodes[0].block_type = window.SUBFLOW.NODES[0];
        }
    };

    return {
        createScheduleConditionNode,
        setupWorkflowNodes,
        updateSubflowNodeType
    };
})(); 