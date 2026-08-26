class GridValidator {
    constructor(editor) {
        window.WorkflowUtils.defineProtectedProperty(this, 'editor', editor);
        this.init();
    }

    init() {
        if(window.nodeInsertionValidatorEnabled) {
            this.nodeInsertionValidator = new NodeInsertionValidator(this.editor);
        }
        this.resetState();
    }

    resetState() {
        this.nodePositions = {};
        this.hasDuplicateNodes = false;
    }

    _validateDuplicateNodes(nodePositions, node) {
        const editor = this.editor, {c:column, r:row} =  editor.getCandR(node.x, node.y);

        if(column && row){
            const nodeKey = column + ',' + row,
            nodeIdentifier = node.wf_node || node.id || node.block_type;
            if(!nodePositions[nodeKey]) {
                nodePositions[nodeKey] = nodeIdentifier;
            } else {
                nodePositions[nodeKey] += ', ' + nodeIdentifier;
                return true;
            }
        }
        return false;
    }

    // To handle all node level validations like duplicate nodes, orphan nodes etc.
    validateNodePositions(node) { 
        try{
            const duplicatePositionFound = this._validateDuplicateNodes(this.nodePositions, node);
            if(duplicatePositionFound) this.hasDuplicateNodes = true;
        }
        catch(error){
            console.error("Exception in GridValidator:validateNodePositions() -", error);
        }
    }

    validateWorkflowNodes(nodes, options){
        try{
            if(nodes.length) {
                this.resetState();
                const start = performance.now();
                for (var i = 0; i < nodes.length; i++) {
                    const node = nodes[i];
                    this.validateNodePositions(node);
                }
                options.performance= performance.now() - start;
                this.logValidationResult(options);
                return  !this.hasDuplicateNodes;
            }
            return true;
        }
        catch(error){
            console.error("Exception in GridValidator:validateWorkflowNodes() -", error);
            return true;
        }
    }

    logValidationResult(options) {
        try{
            const result = {
                nodeAddnlConfig: this.nodePositions,
                isValidWorkflow: !this.hasDuplicateNodes
            }, 
            message =  { "Node Insertion": "validateAdditionalConfigOnInsert()", 
                        "Node Deletion": "validateAdditionalConfigOnDelete()"
                    };
            if(this.hasDuplicateNodes){
                WfValidatorUtils.handleNodeOperations(options.event);
                workflowLogger.invoke(jQuery.extend({
                    eventlabel: `[WORKFLOW_LOGGER_ERROR] - Additional config Validation exception in ${message[options.event] || options.event}`,
                }, options, result));
            } else {
                workflowLogger.invoke(jQuery.extend({action: workflowLogger.addnlConfigValidation}, options, result));
            }
        }
        catch(error){
            console.error("Exception in GridValidator:logValidationResult() -", error);
        }
    }



}