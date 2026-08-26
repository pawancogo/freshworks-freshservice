var AlertWFSerializer = (function($) {

  var methods = {};

  methods.serializeCondition = function(data) {
    if(data.length) {
      data.forEach(function(condition) {
        var propertyName = condition.name;
        switch(propertyName) {
          case 'acknowledged':
            condition.value = condition.operator;
            condition.operator = 'is';
            break;
        }

        if(condition.operator === "not_valid_url" || condition.operator === "valid_url") {
          condition.value = condition.operator;
          condition.operator = 'is';
        }
        
      });
    }
  }

  methods.serializeAction = function(data) {
    if(data.length) {
      data.forEach(function(action) {
        var propertyName = action.name;
        switch(propertyName) {
          case 'acknowledged':
            action.value = '1';
            break;
          case 'suppressed':
            action.value = 'true';
            break;
          case 'send_email_to':
            if(action.email_to && Array.isArray(action.email_to.user)) {
              action.email_to.user = _.map(action.email_to.user, function(userId) {
                return Number(userId);
              });
            }
            break;
        }
      });
    }
  }

  methods.normalizeConditionResponse = function(data) {
    if(data.length) {
      data.forEach(function(condition) {
        var propertyName = condition.name;
        switch(propertyName) {
          case 'acknowledged':
            condition.operator = condition.value;
            condition.value = undefined;
            break;
        }
        if(condition.field_type === "custom_url") {
          condition.operator = condition.value;
          condition.value = undefined;
        }
      });
    }
    return Promise.resolve(1);
  }

  methods.normalizeActionResponse = function(data) {
    var promises = [];
    switch(data.target) {
      case 'send_email':
        var sendAction = data.actions[0];
        if(sendAction && sendAction.email_to && sendAction.email_to.user) {
          var userIds = sendAction.email_to.user.join(',');
          promises.push(new Promise(function(resolve, reject) {
            privateApiAjax({
              url: API_V2_PATH + '/users?id=' + userIds,
              type: 'GET',
              success: function(response) {
                if(response.users) {
                  var users = response.users.map(function(user) {
                    return {
                      id: user.id,
                      name: user.name,
                      email: user.email
                    }
                  });
                  sendAction.init_data = {
                    user_info: users
                  };
                  resolve(sendAction);
                }
                else {
                  reject(response);
                }
              },
              error: function(err) {
                reject(err);
              }
            }, true);
          }));
        }
        break;
      default:
        promises.push(Promise.resolve(1));
    }
    return Promise.all(promises);
  }

  return methods;
  
})(jQuery)