var WorkflowSerializer = (function($) {
  var moduleMapper = {
    alert: AlertWFSerializer
  };

  var methods = {};

  function serailizeSpecialNodes(payload) {
    switch(payload.type) {
      case 'webrequest':
        if(payload.data) {
          if(payload.data.osr_config) {
            payload.data.osr_config = undefined;
          }
          if(payload.data.credential_id != '-1') {
            payload.data.authentication = undefined;
          }
        }
        break;
    }
  }

  methods.serialize = function(payload, module) {
    serailizeSpecialNodes(payload);
    if(payload && payload.data) {
      var payload = payload.data;
      if(payload.any || payload.all) {
        moduleMapper[module].serializeCondition(payload.any || payload.all);
      }
      if(payload.target) {
        moduleMapper[module].serializeAction(payload.actions);
      }
    }
  }

  methods.normalizeResponse = function(payload, module) {
    if(payload && payload.data) {
      var payload = payload.data;
      if(payload.any || payload.all) {
        return moduleMapper[module].normalizeConditionResponse(payload.any || payload.all);
      }
      else if(payload.target) {
        return moduleMapper[module].normalizeActionResponse(payload);
      }
      else {
        return Promise.resolve(1);
      }
    }
    else {
      return Promise.resolve(1);
    }
  }

  return methods;

})(jQuery)