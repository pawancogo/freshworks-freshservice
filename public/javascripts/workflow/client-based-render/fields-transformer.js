var WorkflowFieldsProcessor = (function($) {

  var configStore, methods = {};

  function getNestedChoices(choices, level) {
    var nestedChoices = [];
    switch(level) {
      case 1:
        nestedChoices.push(['', '', [['', '', [['', '']]]]]);
        break;
      case 2:
        nestedChoices.push([['', '', [['', '']]]]);
        break;
      case 3:
        nestedChoices.push([['', '']]);
        break;
    }
    choices.forEach(choice => {
        if(choice.nested_options && choice.nested_options.length) {
          nestedChoices.push([choice.value, choice.value, getNestedChoices(choice.nested_options, level + 1)]);
        }
        else {
          nestedChoices.push([
            choice.value, choice.value, []
          ]);
        }
    });
    return nestedChoices; 
  }

  function getDropdownChoices(choices) {
    return _.map(choices, function(choice) {
      return [choice.id, choice.value]
    });
  }

  //TODO: FOR LOCATION IF ITS FETCHED FROM API
  function getMultiSelectChoicelistChoices(choices) {
    var flatChoices = [];
    choices.forEach(function(choice) {
      // Add parent choice as level0
      flatChoices.push([choice.id, choice.value, 'level0']);
      // Add nested options as level1
      if (choice.nested_options && choice.nested_options.length) {
        choice.nested_options.forEach(function(nestedChoice) {
          flatChoices.push([nestedChoice.id, nestedChoice.value, 'level1']);
        });
      }
    });
    return flatChoices;
  }

  function createOperatorList(data) {
    data.operator_types.forEach(function(operator) {
      var key = operator.name.replaceAll(' ', '_');
      configStore.op_list[key] = I18n.t('js_translations.filter_component.operators.' + key);
    });
    configStore.op_list['done'] = I18n.t('js_translations.filter_component.operators.done');
    configStore.op_list['not_done'] = I18n.t('js_translations.filter_component.operators.not_done');
    configStore.op_list['valid_url'] = I18n.t('js_translations.filter_component.operators.valid_url');
    configStore.op_list['not_valid_url'] = I18n.t('js_translations.filter_component.operators.invalid_url');
  }

  function filterKeys(key, list, opMapping) {
    // Return action values without filtering based on operator list.
    if(key === 'action') {
      return opMapping[key];
    }
    return opMapping[key].filter(function(operator) {
      return list.some(function(op) {
        return op == operator;
      });
    });
  }

  function createOperatorTypes(operatorTypes, opMapping) {
    var operatorList = Object.keys(configStore.op_list);
    var operatorKeys = Object.keys(opMapping);
    operatorKeys.forEach(function(key) {
      if(key === 'date') {
        operatorTypes[key] = {};
        createOperatorTypes(operatorTypes[key], opMapping[key]);
      } 
      else {
        operatorTypes[key] = filterKeys(key, operatorList, opMapping);
      }
    });
  }

  function createCustomViews(module) {
    configStore.custom_views = {};
    (configStore.associated_dropdown[module] || []).forEach(function(obj) {
      if(obj.custom_view) {
        configStore.custom_views[obj.custom_view] = CUSTOM_VIEW_DATA[obj.custom_view];
        switch(obj.custom_view) {
          case 'send_email':
            configStore.custom_views[obj.custom_view].from_email_choices = fromEmailFieldAction;
            configStore.custom_views[obj.custom_view].choices = [];
            break;
        }
      }
    });
  }

  methods.getInitConfigStore = function(module, data) {
    if(module === "asset"){
      configStore = $.extend({}, CONFIG_STORE_CONSTANTS[module][window.workflowAssetType]);
    }else{
    configStore = $.extend({}, CONFIG_STORE_CONSTANTS[module]);
    }
    configStore.business_hour_choices = WORKSPACE_BUSINESS_HOURS;
    createOperatorList(data);
    createOperatorTypes(configStore.op_types, OP_TYPES);
    createCustomViews(module);
    return configStore;
  }

  methods.addHorizontalLine = function(object) {
    object.push({
      name: -1,
      value: '<hr/>'
    });
  }

  methods.getMajorIncidentFieldIds = function(data) {
    var ids = [];
    var typeField = _.find(data.ticket_fields, function(field) {
      return field.name === 'ticket_type';
    });
    if(typeField && typeField.sections && typeField.sections.length) {
      typeField.sections.forEach(function(section) {
        ids = ids.concat(section.ticket_field_ids);
      });
    }
    return ids;
  }

  methods.domTypeHandler = function(node, moduleField) {
    switch(node.domtype) {
      case 'dropdown':
      case 'multiple_select':
        if(node.operatortype === 'multi_select_choicelist') {
          if(moduleField.choices && moduleField.choices.length) {
            node.choices = getMultiSelectChoicelistChoices(moduleField.choices);
          }
        }
        else if(moduleField.choices && moduleField.choices.length) {
          node.choices = getDropdownChoices(moduleField.choices);
        }
        break;
      case 'nested_field':
        node.nested_fields = {
          subcategory: '',
          items: ''
        }
        if(moduleField.nested_fields && moduleField.nested_fields[0]) {
          node.nested_fields['subcategory'] = {
            name: moduleField.nested_fields[0].name,
            label: moduleField.nested_fields[0].label
          };
          if(moduleField.nested_fields[1]) {
            node.nested_fields['items'] = {
              name: moduleField.nested_fields[1].name,
              label: moduleField.nested_fields[1].label
            }
          }
        }
        if(moduleField.choices && moduleField.choices.length) {
          node.choices = getNestedChoices(moduleField.choices, 1);
        }
        break;
    }
  }

  return methods;
})(jQuery)
