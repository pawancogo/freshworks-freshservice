var AmsTransformer = (function($) {

  var configStore = {};

  var methods = {};

  var ignorePlaceholders = ['add_note', 'add_tag', 'acknowledged_at', 'acknowledged', 'service_id', 'suppressed'];

  function handleAssignToFields(action) {
    if(action.name === 'group_id') {
      action.choices = window.groups || [];
    }
    else if(action.name === 'responder_id') {
      action.choices = window.exclude_agents || [];
    }
  }

  function handleConditionData(condition) {
    switch(condition.name) {
      case 'acknowledged_by_id':
        condition.choices = _.filter(agents, function(agent) {
          return agent[0] !== '--';
        });
        break;
    }
  }
  
  function handleMultiSelectAction(action, field, processedActions) {
    var actions = [];
    var operations = ['add', 'remove'];
    operations.forEach(function(operation) {
      var option = $.extend({}, action, {
        value: I18n.t('js_translations.workflows.actions.' + operation + '.options', { field_name: field.label }),
        setter: MULTI_SELECT_SETTERS[operation].setter,
        name: MULTI_SELECT_SETTERS[operation].name_prefix + field.column_name,
        field_name: field.name // to preserve original name for lookup value
      });
      var isActionProcessed = _.some(processedActions, function(item) {
        return item.name === option.name;
      });
      if (!isActionProcessed) {
        WorkflowFieldsProcessor.domTypeHandler(option, field);
        actions.push(option);
      }
    });
    return actions;
  }

  function createConditionsData(data) {
    configStore.conditions = {};
    if(data.alert_fields && data.alert_fields.length) {
      configStore.conditions.alert = [];
      Object.keys(ALERT_CONDITIONS_MAPPING).forEach(function(field) {
        if(field === 'service_id' && window.isD42Enabled) {
          return;
        }

        var alertField = _.find(data.alert_fields, function(alert) {
          return !alert.custom && alert.name === field;
        });
        if(ALERT_CONDITIONS_MAPPING[field].domtype === 'special_field') {
          configStore.special_fields = configStore.special_fields || [];
          configStore.special_fields.push(Object.assign({name: field}, ALERT_CONDITIONS_MAPPING[field]));
        }
        else {
          if(alertField) {
            var condition = {
              name: alertField.name,
              value: alertField.label,
              field_type: 'default_' + alertField.name
            };
            $.extend(condition, ALERT_CONDITIONS_MAPPING[field]);
            WorkflowFieldsProcessor.domTypeHandler(condition, alertField);
            handleConditionData(condition);
            configStore.conditions.alert.push(condition);
          }
        }
      });

      if(data.isCustomFieldEnabled) {
        data.alert_fields.forEach(function(field) {
          if(field.custom) {
              var conditionKey = _.find(Object.keys(ALERT_CONDITIONS_MAPPING), function(fieldType) {
                return field.fieldType === fieldType;
              });
              if(conditionKey) {
                var alertCustomField = {
                  name: field.name,
                  value: field.label,
                  field_type: field.fieldType,
                  choices: field.choices || [],
                  action: 'set_custom_field',
                }
                $.extend(alertCustomField, ALERT_CONDITIONS_MAPPING[conditionKey]);
                WorkflowFieldsProcessor.domTypeHandler(alertCustomField, field);
                configStore.conditions.alert.push(alertCustomField);
              }
          }
        });
      }

    }
  }

  function createActionsData(data) {
    configStore.actions = [];
    if(data.alert_fields) {
      ALERTS_ACTION_ORDER.forEach(function(field) {
        var alertField = _.find(data.alert_fields, function(alert) {
          return !alert.custom && alert.name === field;
        });
        if(alertField) {
          var action = {
            name: alertField.name,
            value: alertField.name === 'add_note' ? alertField.label : I18n.t('js_translations.workflows.actions.set', {data: alertField.label}),
            field_type: alertField.data_type,
            choices: []
          };
          $.extend(action, ALERT_ACTIONS_MAPPING[action.name]);
          
          if(_.include(['acknowledged', 'suppressed'], action.name)) {
            delete action.choices;
            delete action.field_type;
            action.value = I18n.t('js_translations.workflows.actions.mark_as_' + action.name);
          } else {
            WorkflowFieldsProcessor.domTypeHandler(action, alertField);
          }
          configStore.actions.push(action);
        }
      });

      if(data.isCustomFieldEnabled && data.alert_fields.length) {
        configStore.actions.push({
          "name": -1,
          "value": "<hr/>"
        });
  
        data.alert_fields.forEach(function(field) {
          if(field.custom) {
            var custom_field = {
              name: field.name,
              value: I18n.t('js_translations.workflows.alert_fields.set_field_as', {field_name: field.label}),
              field_type: field.fieldType,
              choices: field.choices || [],
              action: 'set_custom_field'
            }
            $.extend(custom_field, ALERT_ACTIONS_MAPPING[field.fieldType]);
            WorkflowFieldsProcessor.domTypeHandler(custom_field, field);
            configStore.actions.push(custom_field);
          }
        });
      }
    }
  }

  function createAssociatedActionsData(data) {
    configStore.associated_actions = [];
    var multiSelectActions = [];
    for(var index = 1; index < configStore.associated_dropdown['alert'].length; index++) {
      configStore.associated_actions.push([]);
      if(data.ticket_fields) {
        var majorIncidentFields = WorkflowFieldsProcessor.getMajorIncidentFieldIds(data);
        var associationObject = configStore.associated_dropdown['alert'][index];
        if(associationObject && !associationObject.custom_view) {
          var associationActionSet = ALERTS_ASSOCIATIONS_MAP[associationObject.name];
          var isUpdateIncidentAction = ['update_incident', 'update_major_incident'].includes(associationObject.name);
          associationActionSet.forEach(function(actionSet, actionIndex) {
            switch(actionSet) {
              case 'ticket_set':
                TICKETS_ACTION_ORDER.ticket_set.forEach(function(field) {
                  var ticketField = _.find(data.ticket_fields, function(ticket) {
                    return ticket.data_type === field;
                  });
                  if(isUpdateIncidentAction && TICKETS_ACTIONS_MAPPING[field].domtype === 'special_field') {
                    configStore.special_fields = configStore.special_fields || [];
                    configStore.special_fields.push(Object.assign({name: field}, TICKETS_ACTIONS_MAPPING[field]));
                  }
                  else if(ticketField) {
                    var action = {
                      name: ticketField.name,
                      value: I18n.t('js_translations.workflows.actions.set', {data: ticketField.label}),
                      field_type: ticketField.data_type,
                      choices: []
                    };
                    $.extend(action, TICKETS_ACTIONS_MAPPING[action.field_type]);
                    WorkflowFieldsProcessor.domTypeHandler(action, ticketField);
                    configStore.associated_actions[index-1].push(action);
                  }
                });
                break;
              case 'ticket_add':
                if(data.static_fields && data.static_fields.ticket && data.static_fields.ticket.actions) {
                  TICKETS_ACTION_ORDER.ticket_add.forEach(function(field) {
                    var staticField = _.find(field === 'subject' ? data.ticket_fields : data.static_fields.ticket.actions, function(statField) {
                      return statField.name === field;
                    });
                    if(staticField) {
                      var action = {
                        name: staticField.name,
                        value: I18n.t((( isUpdateIncidentAction && field === 'subject') ? 'js_translations.workflows.actions.update.' : 'js_translations.workflows.actions.add.') + staticField.name),
                        field_type: field === 'subject' ? staticField.data_type : staticField.field_type,
                        choices: []
                      };
                      $.extend(action, TICKETS_ACTIONS_MAPPING[action.name]);
                      configStore.associated_actions[index-1].push(action);
                    }
                  });
                }
                break;
              case 'assign_to':
                TICKETS_ACTION_ORDER.assign_to.forEach(function(field) {
                  var ticketField = _.find(data.ticket_fields, function(ticket) {
                    return ticket.data_type === field;
                  });
                  if(ticketField) {
                    var action = {
                      value: I18n.t('js_translations.workflows.actions.assign_to.' + ticketField.name),
                      field_type: ticketField.data_type || ticketField.field_type,
                      choices: []
                    };
                    $.extend(action, TICKETS_ACTIONS_MAPPING[action.field_type]);
                    handleAssignToFields(action);
                    configStore.associated_actions[index-1].push(action);
                  }
                });
                break;
              case 'custom_fields':
                data.ticket_fields.forEach(function(field) {
                  if(_.include(['create_incident', 'update_incident'], associationObject.name) && _.include(majorIncidentFields, field.id)) {
                    return;
                  }
                  var action = {
                    name: field.name,
                    value: I18n.t('js_translations.workflows.actions.set', {data: field.label}),
                    field_type: field.data_type || field.field_type,
                    choices: []
                  };
                  switch(action.field_type) {
                    case 'custom_text':
                    case 'custom_paragraph':
                    case 'custom_checkbox':
                    case 'custom_number':
                    case 'custom_decimal':
                    case 'custom_date':
                      $.extend(action, TICKETS_ACTIONS_MAPPING[action.field_type]);
                      break;
                    case 'custom_lookup':
                      $.extend(action, TICKETS_ACTIONS_MAPPING[action.field_type], {
                        name: field.column_name,
                        field_name: field.name,
                        setter: SINGLE_SELECT_SETTERS.set.setter
                      });
                      WorkflowFieldsProcessor.domTypeHandler(action, field);
                      break;
                    case 'custom_dropdown':
                    case 'nested_field':
                      $.extend(action, TICKETS_ACTIONS_MAPPING[action.field_type]);
                      WorkflowFieldsProcessor.domTypeHandler(action, field);
                      break;
                    case 'custom_multi_lookup':
                    case 'custom_multi_select_dropdown':
                      var action = $.extend(action, TICKETS_ACTIONS_MAPPING[action.field_type], {
                        name: field.column_name,
                        field_name: field.name,
                        setter: MULTI_SELECT_SETTERS.set.setter
                      });
                      WorkflowFieldsProcessor.domTypeHandler(action, field);

                      if (isUpdateIncidentAction) {
                        var updateActions = handleMultiSelectAction(action, field, multiSelectActions);
                        multiSelectActions = multiSelectActions.concat(updateActions);
                      }
                      break;
                  }
                  if(action.domtype) {
                    configStore.associated_actions[index-1].push(action);
                  }
                });
                break;
            }
            if(actionIndex < associationActionSet.length - 1) {
              WorkflowFieldsProcessor.addHorizontalLine(configStore.associated_actions[index-1]);
            }
          });   
          if (isUpdateIncidentAction) {
            multiSelectActions.forEach(function(action) {
              configStore.associated_actions[index-1].push(action);
            });
          }
          configStore.associated_actions[index-1].forEach(function(action) {
            if(action.name == 'department') {
              action.name = 'department_id';
            }
          });
        }
      }
    }
  }

  function createPlaceholders(data) {
    configStore.placeholders = {
      alert: {
        alerts: []
      }
    };
    var alertPlaceholders = configStore.placeholders.alert;
    data.alert_fields.forEach(function(field) {
      if(!ignorePlaceholders.includes(field.name)) {
        var translated_field_name = "";
        if(field.custom) {
          translated_field_name = field.label;
        } else {
          translated_field_name = I18n.t('js_translations.workflows.alert_fields.' + field.name);
        }

        alertPlaceholders.alerts.push([
          '{{alert.' + field.name + '}}',
          translated_field_name,
          '',
          field.name
        ]);
      }
    });
  }

  function createEventActions(data) {
    configStore.events.forEach(function(event) {
      if(event.name === 'state' || event.name === 'severity') {
        var fieldObj = _.find(data.alert_fields, function(alertField) {
          return alertField.name === event.name;
        });
        event.choices = _.map(fieldObj.choices, function(choice) {
          return [choice.id, choice.value];
        });
        event.choices.unshift(['--', I18n.t('js_translations.workflows.any')]);
      }
    });
  }
  
  function createReaderData(data) {
    configStore.readers = {};
    configStore.readers.alert_fields = {
      label: I18n.t('js_translations.workflows.alert_fields.title_label'),
      name: 'alert_fields'
    };
    var domtype = { 'AUTO_COMPLETE':[], 'DROPDOWN': [], 'NUMBER': [], 'RELATIONSHIP': [], 'SECTION': [], 'TEXT': [], 'PARAGRAPH': [], 'CHECKBOX': [], 'DECIMAL': [], 'DATE': [], 'URL': [] };
    
    var alert_field_arr = Object.keys(ALERT_CONDITIONS_MAPPING).filter(function(fieldMap) {
      return !ALERT_CONDITIONS_MAPPING[fieldMap].custom && ALERT_CONDITIONS_MAPPING[fieldMap].domtype != 'special_field'
    });

    configStore.readers.alert_fields.choices = {};
    data.alert_fields.forEach(function(field) {
      if(alert_field_arr.includes(field.name)) {
        configStore.readers.alert_fields.choices[field.name] = field.label;
      }
      
      if(data.isCustomFieldEnabled && field.custom && field.fieldType && ALERT_CONDITIONS_MAPPING[field.fieldType]) {
        configStore.readers.alert_fields.choices[field.name] = field.label;
        var fieldType = field.fieldType;
        domtype[ALERT_CONDITIONS_MAPPING[fieldType].domtype.toUpperCase()].push(field.name);
      }

    });

    alert_field_arr.forEach(function(fieldMap, index) { 
      var dom = ALERT_CONDITIONS_MAPPING[fieldMap].domtype;
      var key = dom.toUpperCase();
      if(dom.includes('autocomplete')) {
        key = 'AUTO_COMPLETE';
      }
      domtype[key].push(alert_field_arr[index]);
    });
    configStore.readers.alert_fields.domtype = domtype;
  }

  function createOrchestration(data) {
    var orchestration = [];
    var orch_apps = {};
    Object.values(data.orchestration.installed_apps).forEach(function(installed_app){
      orchestration.push({
        name: installed_app.name,
        value: installed_app.display_name,
        type: "app_actions",
        domtype: "dropdown",
        config: [],
        choices: installed_app.choices
      })

      orch_apps[installed_app.name] = {
        configs: installed_app.configs,
        credentials: installed_app.credentials,
        is_on_premise: installed_app.is_on_premise,
        non_metered: installed_app.non_metered,
        name: installed_app.name,
        display_name: installed_app.display_name,
        app_id: installed_app.app_id,
        id: installed_app.id,
        version_id: installed_app.version_id,
        enabled: installed_app.enabled,
        actions: installed_app.actions
      }
    }) 
    

    orchestration.push({
      "name": "-1",
      "type": "app_actions",
      "value": I18n.t("js_translations.workflow_apps.other_apps"),
      "sep_label": true
    });

    Object.values(data.orchestration.non_installed_apps).forEach(function(non_installed_app){
      var categories = non_installed_app.categories || [{}];
      var category_id = categories[0].id

      var extension_id = non_installed_app.id

      orchestration.push({
        name: non_installed_app.name,
        value: non_installed_app.locale.texts.display_name,
        type: "app_actions",
        extension_id,
        "category_id": category_id,
        "extension_url": '/admin/orchestration_center#' + extension_id
      })
    })

    configStore.orchestration = orchestration
    configStore.orch_apps = orch_apps
  }

  methods.initStoreTransform = function(data) {
    configStore = WorkflowFieldsProcessor.getInitConfigStore('alert', data);
    createEventActions(data);

    createConditionsData(data);
    createActionsData(data);
    createAssociatedActionsData(data);
    createPlaceholders(data);
    createReaderData(data);
    if(data.isOrchNodeEnabled) {
      createOrchestration(data)
    }
    return configStore;
  }

  return methods;
})(jQuery)