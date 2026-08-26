/*
  Custom Logging for the Workflows Module.

  Usage: 

  To log custom data:
    workflowLogger.invoke({ action: ${ActionName}, ...{ additionalParams } }); 
    // Triggers logs for a specific event. Supports sending additional data 
    // Supports sending additional data in the params object, which can be extended inside `getEventData()`.
*/
var workflowLogger = (function () {
    var LOG_DATA_THRESHOLD = 1024, 
    LOG_CHUNK_SIZE = 20,
    ERROR_LOG_PREFIX = "[WORKFLOW_LOGGER_ERROR] - ",
    TRIGGER_EVENTS = {
      init: "INIT",
      newNodeInsert: "ADD_NODE",
      undoInsertNode: "UNDO_ADD_NODE",
      saveInsertNode: "SAVE_ADD_NODE",
      deleteNode: "DELETE_NODE",
      addnlConfigValidation: "ADDNL_CONFIG_VALIDATION"
    }, methods = jQuery.extend({},TRIGGER_EVENTS),
    LOG_MESSAGES = {
        loadEvent: "[WORKFLOW_LOGGER] - Page Load Event",
        addNodeEvent: "[WORKFLOW_LOGGER] - Insert New Node In Progress",
        addClonedNodeEvent: "[WORKFLOW_LOGGER] -  Insert New Cloned Node In Progress",
        undoAddNodeEvent: "[WORKFLOW_LOGGER] - Cancel New Node Save",
        undoAddClonedNodeEvent: "[WORKFLOW_LOGGER] - Cancel New Cloned Node Save",
        undoAddNodeFailure: "[WORKFLOW_LOGGER] - Cancel New Node: log data mismatch",
        saveNewNodeEvent: "[WORKFLOW_LOGGER] - Save New Node",
        saveNewClonedNodeEvent: "[WORKFLOW_LOGGER] - Save New Cloned Node",
        saveNewNodeFailure: "[WORKFLOW_LOGGER] - Save New Node: log data mismatch",
        deleteNodeEvent: "[WORKFLOW_LOGGER] - Delete Node",
        addnlConfigValidation: "[WORKFLOW_LOGGER] - Additional config Frontend Validation"
    }, wfLogContext;

    var wfLogsEnabled = function() {
        return (typeof window.FELogger === 'object' && window.feWorkflowLogsEnabled);
    };

    /**
     * invoke() - Generic function to invoke logger with data specific to params.action.
     *
     * @param {Object} params - Contains event action type & data to be logged.
     * @param {string} params.action - Used to prepare log data specific to passed event action.
     */
    methods.invoke = function(params) {
        try {
            if(wfLogsEnabled()) {
                var logData = getEventData(params);
                if(!logData){return};
                
                logData = JSON.stringify(logData);
                var logChunks = (Math.ceil(logData.length / LOG_DATA_THRESHOLD) > LOG_CHUNK_SIZE) ? splitLogData(logData) : [logData];

                for (var i = 0; i < logChunks.length; i++) {
                    FELogger.info(logChunks[i]);
                }
            }
        } catch(error) {
            console.error("Exception in Worflow FE logger:", error);
        }
    };


    /**
     * error() - Generic function to capture error or exceptions in Worflows.
     *
     * @param {Object} error - Contains error stack or custom exceptions.
     * @param {string} errorMessage - Optional Custom error message to be sent for logs or for altering.
     */
    methods.error = function(error, errorMessage) {
      try {
        errorMessage = errorMessage || "";
        if(wfLogsEnabled()) {
            FELogger.error({
                message: ERROR_LOG_PREFIX + errorMessage,
                error: {
                  message: error.message,
                  stack: error.stack ? error.stack.split('\n') : []
                }
              }
          );
        }
        console.error(error, errorMessage);
      } catch(error) {
          console.error("Exception in Worflow FE error logger:", error);
      }
    };

    

    /**
     * getNodeInsertionLogData() - Generates log data for a newly inserted node, including its details and the positional changes of other nodes after insertion.
     *
     * @param {string} nodeType - The type of the newly inserted node.
     * @param {string} nodeId - ewly inserted Node's ID. 
     * @returns {Object} An object containing details of the new node, movement of other nodes and cloning information (if applicable).
     */
    var getNodeInsertionLogData = function(nodeType, nodeId) {  
      try{      
        var isClonedNode = jQuery('.copy-source-node[id]').eq(0).attr('id'), 
        currentNode = nodeId ? jQuery('#'+nodeId).first() : jQuery('.node.open').first(), data = {
            movingNodes: workflowEditor.movingNodes
        };
        
        if(isClonedNode){
            data.cloneSrcNode  = jQuery('.copy-source-node[id]').eq(0).prop('__data__'); 
        }

        if(currentNode.prop('id')) {
            var newNode = WF_UTILS.getNodeAttrs(jQuery('#'.concat(currentNode.prop('id')))),
            crObj = workflowEditor.getCandR(parseInt(newNode.left), parseInt(newNode.top));
            
            data.currentNode= jQuery.extend({nodeType: nodeType, c: crObj.c, r: crObj.r }, newNode);
        }
        return data;
      }
      catch(e){
        console.error("Exception occured in WF logger getNodeInsertionLogData: ",e);
        return null;
      }
    };

    /**
     * getNodeDeletionLogData() - Generates log data for a deleted node, including its details and the positional changes of other nodes after deletion., 
     * and any related movement changes.
     *
     * @param {Object} data - Data related to the deleted node, thats is sent as API payload.
     * @returns {Object} An object containing details of the deleted node and movement of other nodes (if any).
     */
    var getNodeDeletionLogData = function(data) {
        var deleteElement = jQuery('.node[data-wf_node="' + data.wf_node + '"]');
        var deleteNode = WF_UTILS.getNodeAttrs(jQuery('#'.concat(deleteElement.attr('id'))));
        var crObj = workflowEditor.getCandR(parseInt(deleteNode.left), parseInt(deleteNode.top));
       return {
            deleteNode: jQuery.extend({ c: crObj.c, r: crObj.r }, deleteNode),
            deletedBranch: data.toggle ? '1' : '0',
            movingNodes: workflowEditor.movingNodes
        };
    };

    /**
     * getEventData() - Generates event log data based on the provided action.
     *
     * @param {Object} data - The input data containing the action type and additional details to be logged.
     * @param {string} data.action - The action triggering the event.
     * @returns {Object} The structured event log data.
     */
    var getEventData = function (data) {
        var logData = {}, isClonedNode = !!(wfLogContext && wfLogContext.newNodeData && wfLogContext.newNodeData.cloneSrcNode);
        switch(data.action) {
          case TRIGGER_EVENTS.init:
            return {
                eventLabel: LOG_MESSAGES.loadEvent,
                initData: data.initData
            };

          case TRIGGER_EVENTS.newNodeInsert:
            wfLogContext = {
                newNodeData: getNodeInsertionLogData(data.nodeType, data.nodeId)
            }
            return jQuery.extend(logData, wfLogContext.newNodeData, {
            eventLabel: isClonedNode ? LOG_MESSAGES.addClonedNodeEvent : LOG_MESSAGES.addNodeEvent
            });
  
          case TRIGGER_EVENTS.undoInsertNode:
            if(!wfLogContext){return}
            if(wfLogContext.newNodeData) {
             jQuery.extend(logData, wfLogContext.newNodeData,
                {
                eventLabel: isClonedNode ? LOG_MESSAGES.undoAddClonedNodeEvent : LOG_MESSAGES.undoAddNodeEvent
                }, getWorkflowModelData());
              wfLogContext = null;
              delete logData.movingNodes
              return logData;
            }
            return jQuery.extend({eventLabel: LOG_MESSAGES.undoAddNodeFailure}, getWorkflowModelData());
  
          case TRIGGER_EVENTS.saveInsertNode:
            if(workflowEditor.nodes.length === 1) {
                wfLogContext = {
                    newNodeData: getNodeInsertionLogData("EVENT")
                }
            }
            if(!wfLogContext){return}
            if(wfLogContext.newNodeData) {
              jQuery.extend(logData, wfLogContext.newNodeData, {
                eventLabel: isClonedNode ? LOG_MESSAGES.saveNewClonedNodeEvent : LOG_MESSAGES.saveNewNodeEvent
              });
              logData.currentNode= jQuery.extend({label: data.apiData.label}, wfLogContext.newNodeData.currentNode);
              wfLogContext = null;
              return logData;
            }
            return jQuery.extend({eventLabel: LOG_MESSAGES.saveNewNodeFailure}, getWorkflowModelData());
  
            case TRIGGER_EVENTS.deleteNode:
              return jQuery.extend({
                eventLabel: LOG_MESSAGES.deleteNodeEvent
              }, getNodeDeletionLogData(data.apiData));
            
            case TRIGGER_EVENTS.addnlConfigValidation:
              data.eventLabel = LOG_MESSAGES.addnlConfigValidation
              return data;
            
              default:
                return data;
        }
      };

     var getWorkflowModelData = function() {
        return {
            cachedNode: workflowEditor.cachedNodes,
            renderingNodes: workflowEditor.renderingNodes
        }
     }

     /**
     * splitLogData() - Split Log data to parts to adhere Haystack payload limitations.
     *
     * @param {string} logData - Data to be logged.
     * @returns {Array} An Array containing log data split into chunks based on given threshold.
     */
     var splitLogData = function (logData) {
        var chunks = [],
        totalLength = logData.length,
        chunkSize = LOG_CHUNK_SIZE * LOG_DATA_THRESHOLD,
        totalParts = Math.ceil(totalLength / chunkSize),
        uniqueId = 'log_' + Math.random().toString(36).substr(2, 6);
    
        for (var i = 0; i < totalParts; i++) {
            var start = i * chunkSize, end = start + chunkSize,
            chunk = logData.substring(start, end),
            prefix = uniqueId + ' - ' + (i + 1) + ' of ' + totalParts + ': ';

            chunks.push(prefix + chunk);
        }

        return chunks;
    }

    return methods;
})();
