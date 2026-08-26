var AssetAmsTransformer = (function($) {

  var configStore = {};

  var methods = {};

  function handleConditionData(condition) {
    switch(condition.name) {
      case 'acknowledged_by_id':
        condition.choices = _.filter(agents, function(agent) {
          return agent[0] !== '--';
        });
        break;
    }
  }
  
  function createConditionsData(data) {
    configStore.conditions = {};
    const conditionFields = data[`${window.workflowAssetType}_fields`] || [];
    const DEFAULT_CONDITIONS_MAPPING = ASSET_CONDITIONS_MAPPING[window.workflowAssetType];
    if(conditionFields && conditionFields.length) {
      configStore.conditions.asset = [];
      Object.keys(DEFAULT_CONDITIONS_MAPPING).forEach(function(field) {
        var assetField = _.find(conditionFields, function(asset) {
          return !asset.custom && asset.name === field;
        });
        if(DEFAULT_CONDITIONS_MAPPING[field].domtype === 'special_field') {
          configStore.special_fields = configStore.special_fields || [];
          configStore.special_fields.push(Object.assign({name: field}, DEFAULT_CONDITIONS_MAPPING[field]));
        }
        else {
          if(assetField) {
            if(assetField.name === 'in_service') {
              assetField.choices = DEFAULT_CONDITIONS_MAPPING[field].choices;
            }
            var condition = {
              name: assetField.name,
              value: I18n.t('js_translations.workflows.asset_inventory_fields.' + assetField.name),
              field_type: 'default_' + assetField.name
            };
            $.extend(condition, DEFAULT_CONDITIONS_MAPPING[field]);
            if(assetField.name === 'location_id') {
              condition.choices = data.static_choices.location;
            } else if(assetField.name === 'agent_id') {
              condition.choices = [['', 'None']].concat(data.static_choices.managed_by);
            } else if(assetField.name === 'group_id') {
              condition.choices = [['', 'None']].concat(data.static_choices.managed_by_group);
            }
             else {
              WorkflowFieldsProcessor.domTypeHandler(condition, assetField);
            }
            handleConditionData(condition);
            configStore.conditions.asset.push(condition);
          }
        }
      });
    }
  }

  function createActionsData(data) {
    configStore.actions = [];
    
    const fields = data[`${window.workflowAssetType}_fields`] || [];
    if(fields) {
      ASSET_ACTION_ORDER[window.workflowAssetType].forEach(function(field) {
        var matchField = _.find(fields, function(item) {
          return !item.custom && item.name === field;
        });
        if(matchField) {
          var action = {
            name: matchField.name,
            value: I18n.t('js_translations.workflows.actions.set', {data: I18n.t('js_translations.workflows.asset_inventory_fields.' + matchField.name) }),
            field_type: matchField.data_type,
            choices: []
          };
          $.extend(action, ASSET_ACTIONS_MAPPING[window.workflowAssetType][action.name]);
          if(matchField.name === 'location_id') {
            action.choices = data.static_choices.location;
          } else if(matchField.name === 'agent_id') {
            action.choices = [['', 'None']].concat(data.static_choices.managed_by);
          } else if(matchField.name === 'group_id') {
            action.choices = [['', 'None']].concat(data.static_choices.managed_by_group);
          } else {
            WorkflowFieldsProcessor.domTypeHandler(action, matchField);
          }
          configStore.actions.push(action);
        }
      });
    }

    configStore.actions.push({
      "name": -1,
      "value": "<hr/>"
    });
    configStore.actions = configStore.actions.concat(ASSET_EMAIL_ACTIONS);
  }

  function createOrchestration(data) {
    if(!data.orchestration || !data.orchestration.installed_apps) return;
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

  function createPlaceholders(data) {
    var ignorePlaceholders=['location_id']
    const staticPlaceholders = data.static_choices.placeholders;
    configStore.placeholders = {
      asset: {
        assets: [],
        requester: staticPlaceholders.requester,
        helpdesk: staticPlaceholders.helpdesk,
        system_fields: staticPlaceholders.system_fields,
        webrequest_placeholder: [],
        orchestration_placeholder:[]
      }
    };
    var assetPlaceholders = configStore.placeholders.asset;
    data[`${window.workflowAssetType}_fields`].forEach(function(field) {
      if(!ignorePlaceholders.includes(field.name)) {
        var translated_field_name = "";
        if(field.custom) {
          translated_field_name = field.label;
        } else {
          translated_field_name = I18n.t('js_translations.workflows.asset_inventory_fields.' + field.name);
        }
        assetPlaceholders.assets.push([
       `{{inventory.${field.name}}}`,  // [0] Placeholder syntax
          translated_field_name,            // [1] Display label
          '',                               // [2] Description (empty)
          field.name                        // [3] Field identifier
        ]);
      }
    });
  }
   
  methods.initStoreTransform = function(data) {
    configStore = WorkflowFieldsProcessor.getInitConfigStore('asset', data);
    //init Values to avoid NPE
    configStore.conditions = {};
    configStore.actions = [];
    configStore.associated_actions = [];
    configStore.readers = {};
    configStore.orchestration = [];
    configStore.orch_apps = {};

    createConditionsData(data);
    createActionsData(data);
    if(data.isOrchNodeEnabled) {
      createOrchestration(data)
    }
    createPlaceholders(data);
    return configStore;
  }
  

  return methods;
})(jQuery)