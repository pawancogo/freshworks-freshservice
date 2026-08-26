var ticketForm = function() {}

var businessRulesFormValidator = null;
var loader;
var workspaceId;
var DATASOURCE_ID_BY_NAME = {
  'location': '1',
}
var WS_PREVIEW_SUPPORT_ARTICLE_LINK = 'https://support.freshservice.com/en/support/solutions/articles/50000010585-managing-in-setup-workspaces-to-preview-the-experience-before-publishing';
const MIN_WS_COUNT = 2;

ticketForm.prototype = {
  /*
    Initiate form field rendering
    Ref: ticket_fields_builder.js
    Ref: incident_dynamic_sections.js
  */
  
  //Having this flag to identify if its a firstRender, as renderForm is called again when workspace change. This will be toggled to False at the end of afterRender method
  isFirstRender: true,
  workspaceId: FEATURES.msp && (this.ticketData ? this.ticketData.ticket.workspace_id : (PORTAL.logged_in ? USER_INFO.workspace_ids[0] : undefined)),
  renderForm: function(fieldsData) {
    fieldsData = fieldsData || {};
    fieldsData.ticket_fields = fieldsData.ticket_fields || [];
    // globalFieldIds is initialized below; read safely here. workspace_field may be omitted when WS is not editable in portal.
    var globalIdsForClearCheck = this.globalFieldIds || [];
    var workspaceFieldId = fieldsData.workspace_field && fieldsData.workspace_field.id;
    if (!FEATURES.msp && (!this.showWorkspaceField || !workspaceFieldId || !globalIdsForClearCheck.includes(workspaceFieldId))) {
      this.fieldsContainer.innerHTML = '';
    }

    if (FEATURES.msp) {
      loader = document.querySelector('.results-loader');
      loader.style.display = 'none';
    }

    this.ticket_fields = fieldsData.ticket_fields;
    this.ticketData = fieldsData;
    var field_options = {
      "parent_class"         : "ticket-field",
      "container"            : this.fieldsContainer,
      "enabled"              : true,
      "dropdown_blank"       : true
    };
    var locationParams;

    if(FEATURES.msp) {
      field_options.callbackRequesterChange = function(workspaceId) {
        this.workspaceId = workspaceId;
        this.changeRequesterHandler(workspaceId);
      }.bind(this);
      field_options.workspaceId = this.workspaceId;
      locationParams = {
        avoidLocationCache: true,
        workspaceId: this.workspaceId
      };
    }

    // var asset_field = data.ci_fields;
    var noPlaceholders = ['default_status','default_urgency','default_impact','default_priority'];
    var negletOnEdit = ['default_description', 'default_subject', 'default_requester'];
    var isEdit = this.edit || false;
    this.globalFieldIds = this.globalFieldIds || [];
    var shouldUpdateGlobalFieldIds = this.isFirstRender && PORTAL.multi_workspace_mode;
    var updateGroupFieldChoices = this.updateGroupFieldChoices;
    var updateAgentFieldChoices = this.updateAgentFieldChoices;
    getServiceItemLocations(locationParams).then(function (locations) {
      field_options['location_lf_options'] = locations;
      this.location_lf_options = locations; // caching for incident_dynamic_sections
    }.bind(this)).finally(function(){
      this.ticket_fields.forEach(function(field){
        if(field.field_options && field.field_options.section)
          return;

        
        if (this.globalFieldIds.includes(field.id)) {
          if (field.field_type === 'default_group') updateGroupFieldChoices(field);
          if(FEATURES.msp &&field.field_type === 'default_agent') updateAgentFieldChoices(field);
          return;
        }
        
        if (shouldUpdateGlobalFieldIds && (field.field_name==='workspace_id' || field.workspace_id === PORTAL.global_workspace_display_id)) {
          this.globalFieldIds.push(field.id);
        }

        field_options.dropdown_blank = true;
        field_options.dropdown_disabled = false;

        if(field.field_type == 'default_department'){
          field.department_feature = false;
          field_options.dropdown_blank = PORTAL.logged_in ? Boolean(!field.choices.length) : true;
          if(fieldsData.ticket && fieldsData.ticket.requester_id) {
            field_options.requester_id = fieldsData.ticket.requester_id;
          }

          // If the selected department is not available in the choice
          if(isEdit && field.value !== null) {
            var selectedChoice = field.choices.filter(function(ch) { return ch[1] === field.value})
            if(!selectedChoice.length) field_options.dropdown_blank = true;
          }
            
        } 
        else if(noPlaceholders.includes(field.field_type)) {
          field_options.dropdown_blank = false;
        }
        else if (field.field_type == 'default_workspace' && fieldsData.ticket && fieldsData.ticket.workspace_id) {
          field.value = fieldsData.ticket.workspace_id;
          field_options.dropdown_disabled = true;
        }
        
       if(!isEdit && (field.field_type == 'custom_lookup' || field.field_type == 'custom_multi_lookup')){
         if(fieldsData.current_user || (field.field_options && field.field_options.data_source == DATASOURCE_ID_BY_NAME.location)){
           TicketFieldsBuilder(field,field_options);
          }
        }else if(!(isEdit && negletOnEdit.includes(field.field_type)) || !isEdit){
          TicketFieldsBuilder(field,field_options, fieldsData.ticket);
        }
      }.bind(this));
  
    if(!FEATURES.business_rules) {
      this.sections = new incidentDynamicSections({
        fieldsData : fieldsData.ticket_fields, 
        sections   : fieldsData.sections, 
        container  : this.fieldsContainer, 
        isEdit     : isEdit,
        location_lf_options: this.location_lf_options,
        ticketFieldValues : fieldsData.ticket
      });
    }
    this.afterRender();
   }.bind(this));
  },

  // All functionalities and add event listeners 
  afterRender: function() {
    if (!jQuery(this.form).hasClass('event-attached')) {
      this.afterFormRender();
      this.addValidation();
      this.handleGroupUpdate();
      this.addWorkspaceObserver();
      this.form.addEventListener('submit', this.validate.bind(this));
      jQuery(this.form).addClass('event-attached')
    } else if (this.showWorkspaceField || FEATURES.msp) {
      this.reorderFields();
    }
    if(FEATURES.business_rules){
      $LAB.script(BUSINESS_RULES_CDN).wait($.proxy(function(){
        this.applyBusinessRules();
      },this));
    }
    this.handleWorkspace();

    this.isFirstRender && (this.isFirstRender = false);
  },

  afterFormRender: function() {},

  // remove WS field if one ws choice exist 
  removeWSField: function() {
    const workspaceChoices = jQuery('#new-ticket-form')
      .find('[data-field-name="workspace_id"]')
      .children();
      var wsField = this.fieldsContainer.querySelector('fieldset.default_workspace');  
      var workspaceInfoBanner = this.container.querySelector('.workspace-info-banner');  
      var wsFieldHidden = wsField && wsField.classList.contains('hide-ws-field');
      if (wsFieldHidden && workspaceChoices.length > MIN_WS_COUNT) {
        jQuery(wsField).show().removeClass('hide-ws-field');
        jQuery(workspaceInfoBanner).show().removeClass('hide-ws-field');
        workspaceId = (this.form.querySelector('[name="helpdesk_ticket[workspace_id]"]') || {}).value || PORTAL.global_workspace_display_id;
        selectedOption = workspaceChoices.find(function(option) { return option.value === workspaceId }) || workspaceChoices[0];
        selectedOption.selected = true;
        this.changeWorkspaceHandler(null, {workspaceId: workspaceId});
      } else if (workspaceChoices.length === MIN_WS_COUNT) { 
        // Choices includes global and one local workspace, selecting the local workspace by default
        if (workspaceId === workspaceChoices[1].value && wsFieldHidden) return;
          workspaceId = workspaceChoices[1].value;
          workspaceChoices[1].selected = true;
          this.changeWorkspaceHandler(null, {workspaceId: workspaceId});
          jQuery(wsField).hide().addClass('hide-ws-field');
          jQuery(workspaceInfoBanner).hide().addClass('hide-ws-field');
      }
  },

  addWorkspaceObserver: function() {
    var targetNode = document.querySelector('#new-ticket-form [data-field-name="workspace_id"]');
    if (!targetNode) return;

    var previousOptions = [].slice.call(targetNode.options).map(function(opt) {
        return opt.value;
    });

    targetNode.addEventListener('change', function() {
        var currentOptions = [].slice.call(targetNode.options).map(function(opt) {
            return opt.value;
        });

        var isModified = previousOptions.length !== currentOptions.length || 
            previousOptions.some(function(val, index) { return val !== currentOptions[index]; });

        if (isModified) {
            previousOptions = currentOptions;
            this.removeWSField();
        }
    }.bind(this));
  },

  // Validations on the incident form
  addValidation: function() {
    var validateOptions = {
      ignore: 'fieldset:hidden select, fieldset:hidden input, fieldset:hidden textarea, .ps-multiple input',

      errorPlacement: function(error, element) {

        if (element.prop("type") == "checkbox")
          error.insertAfter(element.parent().next());

        else if(element.hasClass("hasDatePicker") || element.hasClass("timepicker")) 
          error.insertAfter(element.closest('.date-time-box'));

        else if(jQuery(element).attr('id') === 'helpdesk_ticket_email')
          error.insertAfter(jQuery(element).parents('.req-text-container'));

        else if(jQuery(element).hasClass('autocomplete-mask-element'))
          error.insertAfter(element.parent().find('.power-select-container'));

        else if(element.hasClass('mandate-attachment-input')) // for business rules attachment field
            element.parent().append(error);

        else if(element.hasClass('mandate-asset-input'))
            element.parent().append(error);

        else
          error.insertAfter(element);

        if(element.hasClass('required_froala'))
          element.parent().find('div[contenteditable]').attr('aria-describedby', error.attr('id'));
      },
      highlight: function(element, errorClass) {
        if(element.tagName === "SELECT") {
          element.previousSibling.querySelector(".power-select-trigger").classList.add("error-highlight");
        }
        else if(element.classList.contains('hasDatePicker') || element.classList.contains("timepicker")) {
          element.closest(".date-time-box").classList.add("error-field-highlight");
        }
        else if(element.classList.contains('autocomplete-mask-element')) {
          element.parentElement.querySelector('.power-select-trigger').classList.add("error-highlight");
        }
        else
          element.classList.add(errorClass);
      },
      unhighlight: function(element, errorClass) {
        if(element.tagName === "SELECT") {
          element.previousSibling.querySelector(".power-select-trigger").classList.remove("error-highlight");
        }
        else if(element.classList.contains('hasDatePicker') || element.classList.contains("timepicker")) {
          var datetimeParent = element.closest(".date-time-box");
          var dateInput = datetimeParent.querySelector(".date");
          if(dateInput.classList.contains("datetimepair")) {
            dateInput.value && datetimeParent.querySelector(".timepicker").value && datetimeParent.classList.remove("error-field-highlight");
          }
          else {
            dateInput.value && datetimeParent.classList.remove("error-field-highlight");
          }
        }
        else if(element.classList.contains('autocomplete-mask-element')) {
          element.parentElement.querySelector('.power-select-trigger').classList.remove("error-highlight");
        }
        else
          element.classList.remove(errorClass);
      },
      invalidHandler: function(form, validator) {
        if(validator.errorList.length) {
          
          var element = validator.errorList[0].element;
          if(element.classList.contains('required_froala'))
            jQuery(element).parent().find('div[contenteditable]').focus();

          else if(element.tagName === 'SELECT')
            jQuery(element).powerselect().trigger.focus();

          else if(jQuery(element).hasClass('timepicker'))
            jQuery(element).parent().find('select.timepicker-selector').powerselect().trigger.focus();

        }
      },
      showErrors: function (errorMap, errorList) {
        this.defaultShowErrors();
        errorList.forEach(function(error) {
          // Link error message with powerselect
          if(error.element.tagName === 'SELECT')
            jQuery(error.element).powerselect('validated');

          // Link error message with Timepicker
          else if(error.element.classList.contains('timepicker'))
            jQuery(error.element).trigger('invalid');
        });
      }
    };

    // Add the Validation Rules
    jQuery(this.form).validate(validateOptions);
  },

  // Show error messages, if any, on clicking submit.
  validate: function(ev) {
    ev.preventDefault();
    
    if(jQuery(this.form).valid())
      this.submit();  

    return false;
  },
  
  // Handles when the group changes, the agent will be updated
  handleGroupUpdate: function() {
    if(this.form.querySelector('#helpdesk_ticket_group_id')) {
      var updateAgentHandler = this.updateAgent.bind(this);
      this.form.querySelector('#helpdesk_ticket_group_id').addEventListener('change', updateAgentHandler, true)
    }  
  },

  updateGroupFieldChoices: function(field) {
    var groupField = jQuery('#helpdesk_ticket_group_id');
    if (groupField) {
      var selectedValue = groupField.val();
      
      // set group choices
      groupField.find('option:not(:first-child)').remove();
      field.choices.forEach(function(choice){
        groupField.append('<option value="' + choice[1] + '">' + choice[0] + '</option>');
      });

      // set group, agent fields
      if (selectedValue) {
        var selectedOption = groupField.find('option[value="' + selectedValue + '"]');
        if (selectedOption.length) {
          selectedOption.attr('selected', true);
        } else {
          groupField.val('');
          var agentSelect = jQuery('#helpdesk_ticket_responder_id');
          if(agentSelect) {
            agentSelect.html('<option value="">...</option>').val('').trigger('change');
          }
        }
      }
      groupField.trigger('change');
    }
  },

  updateAgentFieldChoices: function(field) {
    var agentField = jQuery('#helpdesk_ticket_responder_id');
    if (agentField.length && field.choices && field.choices.length > 0) {
      var selectedValue = agentField.val();

      // We are ignoring the first option as its empty option "..." so no need to remove it when ticket fields changes
      agentField.find('option:not(:first-child)').remove();
      field.choices.forEach(function(choice){
        agentField.append('<option value="' + choice[1] + '">' + choice[0] + '</option>');
      });
      if (selectedValue) {
        var selectedOption = agentField.find('option[value="' + selectedValue + '"]');
        if (selectedOption.length) {
          selectedOption.attr('selected', true);
        } else {
          agentField.val('');
        }
      }
      agentField.trigger('change');
    }
  },

  handleWorkspace: function() {
    if (!this.showWorkspaceField || this.edit) return;
    var workspaceField = this.form.querySelector('[name="helpdesk_ticket[workspace_id]"]');
    
    if (this.isFirstRender) {
      workspaceField.closest('fieldset').setAttribute('data-position', 0);
      jQuery('#new-ticket-fields').after(PARTIALS.loader({}));
      loader = document.querySelector('.results-loader');
      loader.style.display = 'none';
      loader.classList.add('ws-fields-loader');
    }

    if (!jQuery(workspaceField).hasClass('event-attached')) {
      workspaceField.addEventListener('change', this.changeWorkspaceHandler.bind(this), true);
      jQuery(workspaceField).addClass('event-attached');
    }
  },
  changeWorkspaceHandler: function(ev, wsConfig) {
    wsConfig = wsConfig || {};
    if(!wsConfig.workspaceId && ev.detail === 'CHANGE_TYPE_PROGMATIC') return false;

    workspaceId = wsConfig.workspaceId ? wsConfig.workspaceId : ev.currentTarget.value;
    this.renderWorkspaceSpecificFields(workspaceId);
  },
  changeRequesterHandler: function(workspaceId) {
    loader = document.querySelector('.results-loader');
    this.renderWorkspaceSpecificFields(workspaceId);
  },
  renderWorkspaceSpecificFields: function(workspaceId) {
    loader.style.display = 'block';
    performServerCall({
      url: API_URLS.ticket.new + (workspaceId ? ('?workspace_id=' + workspaceId) : ''),
      method: 'GET'
    }).then(function(fieldsData){
      jQuery('#new-ticket-fields > fieldset:not(.global-field,.attachment)').remove();
      loader.style.display = 'none';
      
      var workspaceField = fieldsData.workspace_field;
      if (workspaceField) {
        fieldsData.ticket_fields.unshift(workspaceField);
      }

      this.renderForm.call(this, fieldsData);
    }.bind(this));
  },
  reorderFields: function() {
    // set data-position
    var field;
    this.ticket_fields.forEach(function(f){
      field = jQuery('#new-ticket-fields > fieldset[data-field-id="' + f.id + '"]');
      if (!field.length && f.default) {
        field = jQuery('#new-ticket-fields > fieldset.global-field.' + f.field_type);
      }
      field.attr('data-position', f.position);
    }.bind(this));
    // set attachment position next to descField
    var descField = this.fieldsContainer.querySelector('fieldset.default_description');
    var attachmentField = this.fieldsContainer.querySelector('fieldset.attachment');
    if (descField && attachmentField) {
      // here + 0.5 is to set attachmentField position inbetween descField and the next formField (to retain with reorder by sort)
      attachmentField.setAttribute('data-position', +descField.dataset.position + 0.5);
    }

    // reorder based on data-position
    setTimeout(function(){
      jQuery('#new-ticket-fields > fieldset')
        .sort(function(a, b) {
          return Number(a.getAttribute('data-position')) - Number(b.getAttribute('data-position'));
        })
        .prependTo('#new-ticket-fields');
    });
  },

  addWorkspaceField: function(fieldsData, queryParamValue) {
    workspaceId = (fieldsData && fieldsData.ticket && fieldsData.ticket.workspace_id) || queryParamValue || null;
    if (PORTAL.multi_workspace_mode) {
      var workspaceField = fieldsData.workspace_field;
      if (workspaceField && workspaceField.visible_in_portal && (this.edit || workspaceField.editable_in_portal) && (workspaceField.choices.length >= MIN_WS_COUNT))  {
        this.globalFieldIds = [];
        this.showWorkspaceField = true;
        workspaceField.editable_in_portal = true;
        if(queryParamValue){
          workspaceField.value = queryParamValue;
        }
        fieldsData.ticket_fields.unshift(workspaceField);
        var wsFieldChoices = workspaceField.choices.length;
        var activeWsCount = workspaceField.choices.filter(function(choice){ return choice.state === 'active'}).length;
        if (wsFieldChoices - activeWsCount > 0) {
          this.draftWsInfoConfig = I18n.t("portal.tickets.draft_ws_info_" + (activeWsCount === 1 ? "singular" : "plural"), { link: WS_PREVIEW_SUPPORT_ARTICLE_LINK, workspace: workspaceField.label })
        }
      } else if (!workspaceId) workspaceId = PORTAL.first_mapped_ws_id;
    } else {
      if (!workspaceId) workspaceId = PORTAL.first_mapped_ws_id;
      var workspaceFieldIndex = (fieldsData.ticket_fields || []).findIndex(function(field){
        return field.field_type === 'default_workspace'
      });
      if (workspaceFieldIndex > -1) {
        fieldsData.ticket_fields.splice(workspaceFieldIndex, 1);
        this.showWorkspaceField = false;
      }
    }
  },

  // Updates the Agent Select based on the group selected
  updateAgent: function(ev) {
    var agentSelect = document.getElementById('helpdesk_ticket_responder_id');
    if(!agentSelect) return

    var agentId = agentSelect.value;
    agentSelect.innerHTML = "<option value=''>...</option>";
    
    performServerCall({
      url: '/helpdesk/commons/group_agents/' + ev.currentTarget.value,
      type: 'GET',
      dataType: false
    }, true).then(function(data) {
      agentSelect.innerHTML = data; 

      agentSelect.value = (agentSelect.querySelector("option[value='" + agentId + "']")) ? agentId : '';
      jQuery(agentSelect).trigger('change');
      if (typeof businessRulesFormValidator !== "undefined" && businessRulesFormValidator){
        businessRulesFormValidator.executeBusinessRules();
      }
    });
  },

  applyBusinessRules: function(){
    var config = this.getConfigsForBusinessRules();
    var url = '/support/v2/tickets/business_rules?form_type=' + config.form_type;
    var workspaceIdToUse = FEATURES.msp ? this.workspaceId : workspaceId;
    if (workspaceIdToUse) {
      url = url + '&workspace_id=' + workspaceIdToUse;
    }
    this.prepareLocationField(); 
    
    var ticket_fields = this.edit ? this.ticket_fields.filter(function(f) { return f.field_type !== 'default_workspace'}) : this.ticket_fields;
    return performServerCall({
      url: url,
      type: 'GET',
      dataType: 'json',
    }, true).then(function(data){
      if(data.business_rules){
        this.preprocessBusinessRules(data.business_rules);
        var isBusinessRulesPresent = data.business_rules.length > 0;
        // This is required at ticket fields builder, where we set options for lookups (departments/agent ids)
        jQuery.extend(config, {systemData: data.systemData});
        businessRulesFormValidator = isBusinessRulesPresent && new BusinessRules(data.business_rules, ticket_fields, data.user, config, data.workspace);
        this.sections = new incidentDynamicSections({
          fieldsData : this.ticketData.ticket_fields, 
          sections   : this.ticketData.sections, 
          container  : this.fieldsContainer, 
          isEdit     : this.edit || false,
          businessRules: isBusinessRulesPresent && businessRulesFormValidator,
          location_lf_options: this.location_lf_options,
          ticketFieldValues : this.ticketData.ticket
        });
        isBusinessRulesPresent && businessRulesFormValidator.init();

        //ticket BR precedence on show/hide attachments on ticket as well as items
        if(TEMP_FLAGS.allow_attachment_in_bundle_items && typeof businessRulesFormValidator.showOrHideBRConfigured == 'boolean') {
            $('.attach-show-container').not('.note-detail-card .attach-show-container').toggle(businessRulesFormValidator.showOrHideBRConfigured);
        }
        this.removeSubmitButton();
      }
    }.bind(this));
  },

  removeSubmitButton: function() {},

  prepareLocationField: function() {
     var locationOptions;
     if (this.location_lf_options)
      locationOptions = frameLocationLFOptions(this.location_lf_options, []);
     else
      return;
    this.ticket_fields.forEach(function(field){
      if((field.field_type == 'custom_lookup' || field.field_type == 'custom_multi_lookup') && field.field_options && field.field_options.data_source == '1')
       field.choices = locationOptions;
      }.bind(this));

  },

  preprocessBusinessRules: function(businessRules) {
    businessRules.forEach(function(rule) {
      var conditionData = rule.condition_data.all || rule.condition_data.any;
      if (!conditionData) return;

      conditionData.forEach(function(condition) {
        if ((condition.name === 'status' && condition.evaluate_on === 'current_entity') || (condition.name === 'department_ids' && condition.evaluate_on === 'current_user')) {
          var value = condition.value;
          
          if (typeof value === 'string') 
            condition.value = parseInt(value);
          else if (Array.isArray(value))
            value.forEach(function(valueElement, index) {
              value[index] = parseInt(valueElement);
            });
        }
      });
    });
  }
};
