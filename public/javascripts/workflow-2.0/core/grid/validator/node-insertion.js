class NodeInsertionValidator {
    constructor(editor) {
        this.editor = editor;
        this.workflowModule = null;
        this.workflowType = null;
        this.validationRules = null;
    }

    init(workflowModule, workflowType) {
        this.workflowModule = workflowModule;
        this.workflowType = workflowType;
        this.validationRules = this.generateNodeEligibilityRules(workflowModule, workflowType);
    }

    generateNodeEligibilityRules(workflowModule, workflowType) {
        const $ = jQuery,
            constant = window.WORKFLOW,
            modules = constant.MODULES,
            types = constant.TYPES,
            nodeType = constant.NODE_TYPES;

        const commonScheduleAutomatorRule = {
            [types.SCHEDULE]: {
                terminalNodes: [nodeType.SCHEDULE]
            }
        }

        const ticketEventSubflowRules = () => ({
            validPrevNodes: {
                [nodeType.EVENT]: [nodeType.ACTION, nodeType.APPROVAL]
            }
        });

        const problemEventSubflowRules = () => ({
            validPrevNodes: {
                [nodeType.EVENT]: [nodeType.ACTION]
            }
        });

        const taskEventSubflowRules = () => ({
            terminalNodes: [nodeType.APPROVAL]
        });

        const ticketModuleRules = $.extend(true, {
            [types.EVENT]: ticketEventSubflowRules(),
            [types.SUBFLOW]: ticketEventSubflowRules()
        }, commonScheduleAutomatorRule);

        const problemModuleRules = $.extend(true, {
            [types.EVENT]: problemEventSubflowRules(),
            [types.SUBFLOW]: problemEventSubflowRules()
        }, commonScheduleAutomatorRule);

        if(workflowModule === modules.ALERT) {
            workflowType = window.WORKFLOW_TYPE[workflowType] || workflowType ;
        }

        switch(workflowModule) {
            case modules.TICKET:
            case modules.CHANGE:
                return ticketModuleRules[workflowType];
            case modules.PROBLEM:
            case modules.RELEASE:
            case modules.ASSET:
                return problemModuleRules[workflowType];
            case modules.TASK:
                const taskModuleRules =  $.extend(true, {
                    [types.EVENT]: taskEventSubflowRules(),
                    [types.SUBFLOW]: taskEventSubflowRules()
                }, problemModuleRules);
                return taskModuleRules[workflowType];
            case modules.ALERT:
                return {
                    [types.EVENT]: {
                        blockedNodes: [nodeType.EVENT]
                    }
                }[workflowType];
            case modules.APPLICATION_USER:
                return commonScheduleAutomatorRule[workflowType];
            default:
                return null;
        }
    }

    getNodeType(node) {
        return this.editor.isApprovalAction(node) ? node.type.toUpperCase() : node.block_type;
    }

    validateBlockedNodes(nodeType) {
        if (!this.validationRules) return true;

        var blockedNodes = this.validationRules.blockedNodes;

        if (blockedNodes) {
            return !_.include(blockedNodes, nodeType);
        }
        return true;
    }

    validateTerminalNodes(nodeType, hoveredNodeType, nextNode) {
        if (!this.validationRules) return true;

        var terminalNodeRules = this.validationRules.terminalNodes;

        if (terminalNodeRules) {
            if (_.include(terminalNodeRules, hoveredNodeType)) {
                return false;
            }

            if (nextNode) {
                if (_.include(terminalNodeRules, nodeType)) {
                    return false;
                }
            }
        }
        return true;
    }

    validatePreviousNode(nodeType, currentHoveredNode, hoveredNodeType, isApprovalNodeParent) {
        if (!this.validationRules) return true;

        if (!this.isValidPrevNode(hoveredNodeType, nodeType)) {
            return false;
        }
        
        if (
            nodeType === window.WORKFLOW.NODE_TYPES.EVENT &&
            isApprovalNodeParent &&
            currentHoveredNode.target
        ) {
            return false;
        }
        
        return true;
    }

    validateNextNode(nodeType, nextNodeType) {
        if (!this.validationRules) return true;

        if (nextNodeType && !this.isValidPrevNode(nodeType, nextNodeType)) {
            return false;
        }
        return true;
    }

    isValidPrevNode(prevNodeType, nodeType) {
        var validPrevNodes = this.validationRules.validPrevNodes && this.validationRules.validPrevNodes[nodeType];
        return validPrevNodes ? _.include(validPrevNodes, prevNodeType) : true;
    }

    validate(currentHoveredNode, nodeType, isVertical) {

        var editor = this.editor,
            hoveredNodeType = this.getNodeType(currentHoveredNode),
            isApprovalNodeParent = hoveredNodeType === window.WORKFLOW.NODE_TYPES.APPROVAL,
            isMultiTargetParent = editor.supportsTwoTargets(currentHoveredNode) && typeof currentHoveredNode.target !== "string",
            cloneSourceNodeID  = jQuery('.copy-source-node[id]').attr('id'), 
            cloneSourceNodeType, nextNodeID, nextNode, nextNodeType;
        
        if (cloneSourceNodeID) {
            cloneSourceNodeType = this.getNodeType(editor.grid[cloneSourceNodeID]);
            nodeType = cloneSourceNodeType || nodeType;
        }

        if (!this.validateBlockedNodes(nodeType)) { return false; }
        
        if (currentHoveredNode.target) {
            nextNodeID = isMultiTargetParent ? currentHoveredNode.target[isVertical ? 0 : 1] : currentHoveredNode.target;
            nextNode = editor.grid[nextNodeID];
            if (nextNode) {
                nextNodeType = this.getNodeType(nextNode);
            }
        }

        if (!this.validateTerminalNodes(nodeType, hoveredNodeType, nextNode)) { return false; }

        if (!isMultiTargetParent) {
            //For Single Target nodes, user should be not be able to add nodes in other direction
            if ((currentHoveredNode.has_down_connection == 1 && !isVertical) || (currentHoveredNode.has_connection == 1 && isVertical)) {
                return false;
            }
        }

        if (this.workflowType == window.WORKFLOW.TYPES.SCHEDULE) {
            //For Scheduled Workflows Primary Condition Node Should Not have a 'NO branch'
            if (hoveredNodeType == window.WORKFLOW.NODE_TYPES.CONDITION && currentHoveredNode.id == 'C2R1' && isVertical) {
                return false;
            }
        }

        if (!this.validatePreviousNode(nodeType, currentHoveredNode, hoveredNodeType, isApprovalNodeParent)) { return false; }
        if (nextNode && !this.validateNextNode(nodeType, nextNodeType)) { return false; }

        return true;
    }
}