var WorkflowLifecycleService = (function($) {

  function workflowRequest(opts) {
    if(window.WorkflowSerializer && opts.payload && opts.module === 'alert') {
      window.WorkflowSerializer.serialize(opts.payload, opts.module);
    }
    return new Promise(function(resolve, reject) {
      var requestObject = {
        url: opts.url,
        type: opts.type,
        contentType: "application/json",
        success: function(data) {
          if(window.WorkflowSerializer && opts.module === 'alert') {
            window.WorkflowSerializer.normalizeResponse(data, opts.module).then(function() {
              resolve(data);
            });
          }
          else {
            resolve(data);
          }
        },
        error: function(err) {
          reject(err);
        }
      };
      if(opts.payload && (opts.type === 'POST' || opts.type === 'PUT' || opts.type === 'DELETE')) {
        // Don't force JSON dataType for feedback endpoint as it returns empty response
        if(opts.url !== FEEDBACK_WIDGET_URL) {
          requestObject.dataType = 'json';
        }
        var hiddenObj = opts.payload.hidden_stage;
        if(hiddenObj && hiddenObj.data) {
          hiddenObj.data = JSON.parse(hiddenObj.data);
        }
        requestObject.data = ItilUtil.jsonStringifyWrapper(opts.payload);
      }
      if(opts.onComplete) {
        requestObject.complete = opts.onComplete;
      }
      privateApiAjax(requestObject);
    });
  }
  function redirectToWorkflowEditPage(module, workflowId, workspaceId){
    var automatorPath = module=='asset' && window.isWaasAssetWorkflowEnabled ? 'itam_automators' : module + '_automators';
    window.location.href ="/ws/" +  workspaceId +"/admin/" + automatorPath + "/" +workflowId +"/edit";
  }

  function errorHandling(response) {
    var errorObj = JSON.parse(response.responseText);
    if(errorObj && errorObj.errors) {
      errorObj.errors.forEach(function(error) {
        switch(error.code) {
          case 'WF-COM-103':
            if(error.field === 'name') {
              toastr.error(I18n.t('js_translations.wf_create_sidebar.name_taken'));
            }
            break;
          case 'WF-COM-109':
            if(error.field === 'name') {
              toastr.error(I18n.t('js_translations.wf_create_sidebar.invalid_name'));
            }
            break;
          case 'WF-COM-108':
            if(error.field === 'uri') {
              toastr.error(I18n.t('js_translations.wf_webrequest.invalid_url'))
            }
            break;
          default:
            toastr.error(I18n.t('js_translations.common.something_went_wrong'));
        }
      })
    }
  }

  var methods = {};

  methods.createWorkflow = function(module, payload, workspaceId) {
    var url = WORKFLOW_APIS.find.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'POST';
    workflowRequest({
      module: module,
      url: url,
      type: type,
      payload: payload
    }).then(function(workflow) {
  
      redirectToWorkflowEditPage(module, workflow.id, workspaceId);
    }).catch(function(response) {
      errorHandling(response);
    });
  }

  methods.getWorkflow = function(module, id) {
    var url = WORKFLOW_APIS.findById.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'GET';
    return workflowRequest({
      module: module,
      url: url,
      type: type
    });
  }

  methods.editWorkflow = function(module, id, payload) {
    var url = WORKFLOW_APIS.findById.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'PUT';
    return workflowRequest({
      module: module,
      url: url,
      type: type,
      payload: payload
    });
  }

  methods.checkName = function (module, meta, payload) {
    var url = WORKFLOW_APIS.checkName
      .replace("{module_id}", MODULE_CONSTANTS[module])
      .replace("{id}", meta.id)
      .replace("{workspace_id}", meta.workspaceId)
      .replace("{workflow_name}", encodeURIComponent(payload.name));
    return workflowRequest({
      module: module,
      url: url,
      type: "GET",
      payload: payload,
    })
  }

  methods.cloneWorkflow = function (module, meta, payload) {
    var url = WORKFLOW_APIS.cloneWf
      .replace("{module_id}", MODULE_CONSTANTS[module])
      .replace("{id}", meta.id)
      .replace("{workspace_id}", meta.workspaceId);
    return workflowRequest({
      module: module,
      url: url,
      type: "POST",
      payload: payload,
    }).then(function (workflow){
        redirectToWorkflowEditPage(module, workflow.id, meta.workspaceId );
    });
  };

  methods.getEditData = function(module, id) {
    var url = WORKFLOW_APIS.editData.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'GET';
    return workflowRequest({
      module: module,
      url: url,
      type: type
    });
  }

  methods.configStore = function(module) {
    var url = WORKFLOW_APIS.configStore(module).replace('{module_id}', MODULE_CONSTANTS[module]).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'GET';
    return workflowRequest({
      module: module,
      url: url,
      type: type
    });
  }

  methods.submitAutomatorFeedBack = function (module, msg) {
    var url = FEEDBACK_WIDGET_URL;
    var type = 'POST';
    var payload = FEEDBACK_MODULES[module].default_request_params
    payload.feedback_msg = msg;
    return workflowRequest({ url, type, module, payload })
  }

  methods.saveEvent = function(module, id, payload, nodeId) {
    payload.data = JSON.parse(payload.data);
    payload.data = Object.assign(payload.data, {
      performer: {
        type: '3'
      }
    });
    var url = nodeId ? WORKFLOW_APIS.updateEvent : WORKFLOW_APIS.createEvent;
    url = url.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{node_id}', nodeId).replace('{workspace_id}', CURRENT_WS_ID);
    var type = nodeId ? 'PUT' : 'POST';
    return workflowRequest({
      module: module,
      url: url,
      type: type,
      payload: payload
    });
  }

  methods.getEvent = function(module, id, eventId) {
    var url = WORKFLOW_APIS.getEvent.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{event_id}', eventId).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'GET';
    return workflowRequest({
      module: module,
      url: url,
      type: type
    });
  }

  methods.saveNode = function(module, id, payload, nodeId) {
    payload.data = JSON.parse(payload.data);
    // Later this handling will be changed based on the associate dropdown list.
    if(payload.data.target === 'alert') {
      payload.data.target = 'update_alert';
    }
    var url = nodeId ? WORKFLOW_APIS.updateNode : WORKFLOW_APIS.createNode;
    url = url.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{node_id}', nodeId).replace('{workspace_id}', CURRENT_WS_ID);
    var type = nodeId ? 'PUT' : 'POST';
    return workflowRequest({
      module: module,
      url: url,
      type: type,
      payload: payload
    });
  }

  methods.getNode = function(module, id, nodeId) {
    var url = WORKFLOW_APIS.getNode.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{node_id}', nodeId).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'GET';
    return workflowRequest({
      module: module,
      url: url,
      type: type
    });
  }
  
  methods.deleteWorkflow = function(module, id) {
    var url = WORKFLOW_APIS.findById.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'DELETE';
    return workflowRequest({
      module: module,
      url: url,
      type: type
    });
  }

  methods.deleteEvent = function(module, eventId, id, payload) {
    var url = WORKFLOW_APIS.getEvent.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{event_id}', eventId).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'DELETE';
    return workflowRequest({
      module: module,
      url: url,
      type: type,
      payload: payload
    });
  }

  methods.deleteNode = function(module, nodeId, id, payload) {
    var url = WORKFLOW_APIS.getNode.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{node_id}', nodeId).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'DELETE';
    return workflowRequest({
      module: module,
      url: url,
      type: type,
      payload: payload
    });
  }

  methods.testAppAction = function(module, id, payload, onComplete) {
    var url = WORKFLOW_APIS.testAppAction.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'POST';
    if(payload.osr_config) {
      payload.osr_config = undefined;
    }
    if(payload.credential_id != '-1') {
      payload.authentication = undefined;
    }
    return workflowRequest({
      module: module,
      url: url,
      type: type,
      payload: payload,
      onComplete: onComplete
    }).catch(function(response) {
      errorHandling(response);
      return Promise.reject(1);
    });
  }

  methods.previewAppAction = function(module, id, payload) {
    var url = WORKFLOW_APIS.previewAppAction.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'GET';
    url = url + '?preview_code=' + payload.preview_code;
    return workflowRequest({
      module: module,
      url: url,
      type: type
    }).catch(function(response) {
      errorHandling(response);
    });
  }

  methods.previewOrchAction = function(module, id, payload) {
    var url = WORKFLOW_APIS.previewOrchAction.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'GET';
    url = url + '?preview_code=' + payload.preview_code;
    return workflowRequest({
      module: module,
      url: url,
      type: type
    }).catch(function(response) {
      errorHandling(response);
    });
  }

  methods.createVersion = function(module, id) {
    var url = WORKFLOW_APIS.createVersion.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID);
    var type = 'POST';
    return workflowRequest({
      module: module,
      url: url,
      type: type,
    });
  }

  methods.getBusinessObjects = function() {
    return workflowRequest({
      url: WORKFLOW_APIS.getBusinessObjects,
      type: 'GET'
    });
  }

  methods.previewReader = function(module, id, lookup_id, data) {
    return workflowRequest({
      module: module,
      url: WORKFLOW_APIS.previewReaderData.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{business_object_id}', lookup_id).replace('{workspace_id}', CURRENT_WS_ID),
      type: 'POST',
      payload: data
    })
  }

  methods.getNodesData = function(module, id) {
    return workflowRequest({
      module: module,
      url: WORKFLOW_APIS.getNodesData.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID),
      type: 'GET',
    })
  }

  methods.testOrchAppActions = function(module, id, data) {
    return workflowRequest({
      url: WORKFLOW_APIS.testOrchAction.replace('{module_id}', MODULE_CONSTANTS[module]).replace('{id}', id).replace('{workspace_id}', CURRENT_WS_ID),
      type: 'POST',
      payload: data
    })
  }

  return methods;
})(jQuery);
