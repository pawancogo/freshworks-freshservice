!(function($){
  window.userFields = function(field_map, field_map_inverse){

    this.fieldTemplate = {
      label:                    I18n.t("js_translations.ticket_fields.untitled"),
      label_in_portal:          "",
      custom:                   true,
      required:                 false,
      editable:                 true,
      visible_in_portal:        true,
      field_options:{
        agent_field:            false,
        visible_in_portal:      true,
        date_only:              true
      },
      editable_in_portal:       true,
      editable_in_agent_portal: true,
      visible_in_agent_portal:  true,
      visible:                  true,
      required_for_closure:     false,
      id:                       null,
      choices:                  [],
      levels:                   [],
      field_type:               "",
      action:                   "create"
    };
    this.tab = {
      activeTab: 'requesterFields',
      inActiveTab: 'agentFields'
    };
    this.custom_field_options = {};
    this.field_map = field_map;
    this.field_map_inverse = field_map_inverse;
    this.eventNamespace = 'USERS_CUSTOM_FIELDS';
    this.clickNameSpace = 'click.USERS_CUSTOM_FIELDS';

  };

  userFields.prototype = {
    init: function(field_options,formName, dragDrop) {
      this.initFormBuilder(field_options,formName, dragDrop);
      this.bindEvents();
      this.generateAgentFormFields();
      this.redirectToAgentTab();
      this.formSubmit();
      this.setStickyHeader(this.tab.activeTab);
      this.addToolTip();
      this.hideCheckIconOnSecondaryEmail();
    },

    initFormBuilder: function(field_options, fName, dragDrop){
      this.getCustomFieldOptions(fName, dragDrop);
      this.genericFormBuilder(field_options);
      this.initGenericCustomFields(fName);
    },

    genericFormBuilder: function(fields) {
      var self = this;
      var field_options;
      jQuery.each(fields,function(index,field){
        jQuery.extend(true, field, {"custom_dom_type":"custom_"+field.dom_type});
        field_options = JSON.parse(field.field_options);
        field.field_options = field_options;
        if(!(self.tab.activeTab === "agentFields" && field.name === "email")) {
          users_generic_form_builder.init_cf(field, self.field_map, jQuery.extend(true, self.custom_field_options) ,"");
        }
      });
    },

    initGenericCustomFields: function(formName){
      var self = this;
      var custom_fields_init_data = {
        formContainer: $("form#updateform_"+formName),
        dialogContainer: $("div#NewCustomFieldsDialog_"+formName),
        propertiesContainer: $("#ItemFieldProperties_"+formName),
        displayContainer: $("ul#"+formName+"-custom-item-field-form"),
        fieldTemplate: self.fieldTemplate,
        custom_field_options: self.custom_field_options,
        custom_field_type_map: self.field_map,
        custom_field_type_map_inverse: self.field_map_inverse
      };
      self.genericCustomFields = new GenericCustomFields(custom_fields_init_data);
      self.genericCustomFields.init();
    },

    getFullCustomFieldJson: function(formContainer) {
      var self = this;
      var allfields = this.genericCustomFields.getCustomFieldJson(self.agent_next_position, formContainer);
      return allfields;
    },

    formSubmit: function(){
      var self = this;
      jQuery(document).on(self.clickNameSpace, '.save-custom-form', function(e){
        e.preventDefault();
        var activeForm = jQuery("#requesterFields").hasClass('active');
        var $form;
        var $formContainer;
        if(activeForm){
          $form = jQuery('form#updateform_requester');
          $formContainer = jQuery("ul#requester-custom-item-field-form");
        } else {
          $form = jQuery('form#updateform_agents');
          $formContainer = jQuery("ul#agents-custom-item-field-form");
        }
        var jsonData = self.getFullCustomFieldJson($formContainer);
        $form.find("#field_values").val(jsonData.fs_toJSON());
        this.value = I18n.t("js_translations.saving");
        if($form.valid())
        {
          $form.submit();
        }
      });
    },

    generateAgentFormFields: function() {
      var self = this;
      jQuery(document).on(self.clickNameSpace,'#agentFieldsTab', function(e){
        if (!JSON.parse(sessionStorage.getItem('agentFieldsRendered'))) {
          var all_field_options = {};
          jQuery.ajax({
            type: 'GET',
            contentType: "application/json",
            url: '/agents/fields',
            success: function(data) {
              all_field_options = data.fields;
              self.agent_next_position = data.meta.next_position;
              self.initFormBuilder(all_field_options, "agents", true);
            }
          });
          sessionStorage.setItem('agentFieldsRendered','true');
        }
      });
    },

    setActiveTab: function(tabId) {
      var $agentTitle = jQuery('#custom_fields_wrapper .agents-tab-text');
      if(tabId === 'agentFields') {
        $agentTitle.show();
        this.tab.activeTab = 'agentFields';
        this.tab.inActiveTab = 'requesterFields';
      } else {
        $agentTitle.hide();
        this.tab.activeTab = 'requesterFields';
        this.tab.inActiveTab = 'agentFields';
      }
    },

    changeTab: function(tab){
      var self = this;
      self.setActiveTab(tab);
      jQuery('.nav-tabs li,.tab-content .tab-pane').removeClass('active');
      jQuery("#"+tab).addClass('active');
      jQuery("#"+tab+"Tab").parent('li').addClass('active');
      self.setStickyHeader(self.tab.activeTab);
    },

    bindEvents: function(){
      var self = this;

      jQuery("a[data-toggle='tabs']").on(self.clickNameSpace, function(){
        if(!JSON.parse(localStorage.getItem('isFormModified'))) {
          var activateTab = jQuery(this).data('content');
          self.changeTab(activateTab);
        } else {
          ItilUtil.showFDPrompt($("#users_form_submit_confirm"));
        }
      });

      jQuery(document).on(self.clickNameSpace, '#save-users-warning-msg-submit', function(){
        self.changeTab(self.tab.inActiveTab);
        window.location.reload();
      });
    },

    setStickyHeader: function(activeTab){
      var $targetTabContent = jQuery('.user-custom-fields-container #'+activeTab);
      var headerHt = jQuery('.user-custom-fields-container').find('.sticky-header-wrapper').outerHeight();
      var primaryHeaderHt = $('#header-top-bar').outerHeight();
      var $toolbar = $targetTabContent.find('.field-picker');
      $toolbar.stick_in_parent({ offset_top: headerHt + primaryHeaderHt, parent: $targetTabContent.find('[id$="-forms-section"]') });
    },

    redirectToAgentTab: function(){
      var hashPath = window.location.hash;
      var isAgentTabActive = JSON.parse(sessionStorage.getItem('agentTabActive'));
      if( hashPath === '#agentsField' && !isAgentTabActive ) {
        sessionStorage.setItem('agentTabActive','true');
        jQuery('#agentFieldsTab').trigger('click');
        this.changeTab('agentFields');
      } 
    },

    resetSession: function(){
      sessionStorage.removeItem('agentFieldsRendered');
      sessionStorage.removeItem('agentTabActive');
    },

    getCustomFieldOptions: function(formName, dragDrop){

      this.custom_field_options = {
        "parent_div_class"      : "" ,
        "main_element_type"     : "li",
        "label_class"           : "",
        "label_parent_class"    : "",
        "element_class"         : "",
        "element_parent_class"  : "",
        "container"             : "#"+formName+"_custom_field",
        "options_wrapper"       : true,
        "drag_drop_field"       : dragDrop,
        "dependent_hide"        : true,
        "enabled"               : false,
        "replace_container"     : false,
        "level"                 : 1,
        "dropdown_blank"        : false,
        "ignore_required"       : true
      }

    },
    addToolTip: function() {
      jQuery('#primary-email input').attr(
        {'title':'<div class="req-agent-fields-tooltip"><p class="tooltip-field">' + I18n.t("js_translations.conversational_ui.field_edit_or_delete")
                  +'</p><p class="tooltip-field">' + I18n.t("js_translations.conversational_ui.field_not_reordered") + '</p></div>',
        'data-html': 'true',
        'class':'tooltip'});
    },
    hideCheckIconOnSecondaryEmail: function() {
      if($('#requester-custom-item-field-form').data('is_freshid_v2_enabled')) {
        var isSecondaryEmail;
        jQuery(document).on('click', '#requester_custom_field li', function() {
          isSecondaryEmail = $(this).find('input[type=email]').length > 0;
          jQuery('#ItemFieldProperties_requester .checkbox-section').toggleClass('hideTickIcon', isSecondaryEmail);
        });
      }
    }
  };
}(window.jQuery));