(function($) {
  window.customFieldsForm = function(options) {
    var fieldTemplate = {
      'ticket': {
        label_in_portal:        "",
        description:            "",
        active:                 true,
        required:               false,
        required_for_closure:   false,
        visible_in_portal:      true,
        editable_in_portal:     true,
        required_in_portal:     false,
        portalcc:               false,
        portalcc_to:            "all",
        custom_form_type:      'ticket',
        attach_ci_visible:      true,
        visible_in_approvals_page: false
      },
      'problem': {
        label_in_portal:        false,
        description:            "",
        active:                 true,
        required:               false,
        required_for_closure:   false,
        visible_in_portal:      false,
        editable_in_portal:     false,
        required_in_portal:     false,
        portalcc:               false,
        portalcc_to:            "all",
        custom_form_type:      'problem'
      },
      'release': {
        label_in_portal:        false,
        description:            "",
        active:                 true,
        required:               false,
        required_for_closure:   false,
        visible_in_portal:      false,
        editable_in_portal:     false,
        required_in_portal:     false,
        portalcc:               false,
        portalcc_to:            "all",
        custom_form_type:      'release'
      },
      'change': {
        label_in_portal:        false,
        description:            "",
        active:                 true,
        required:               false,
        required_for_closure:   false,
        visible_in_portal:      true,
        editable_in_portal:     true,
        required_in_portal:     false,
        portalcc:               false,
        visible_in_approvals_page: false,
        portalcc_to:            "all",
        custom_form_type:      'change'
      },
      'contact': {
        label_in_portal:        "",
        visible_in_portal:      true,
        editable_in_portal:     true,
        editable_in_signup:     false,
        required_in_portal:     false,
        custom_form_type:      'contact'
      },
      'company': {
        custom_form_type:      'company'
      }
    }

    var defaults = {
        formContainer:      options.formContainer,
        planningContainer:  options.planningContainer,
        staticContainer:    options.staticContainer,
        workspaceContainer: options.workspaceContainer,
        fieldValues:        options.fieldValues,
        submitForm:         options.submitForm,
        customFieldItem:    '.custom-fields li',
        customFieldsWrapper:'.custom-fields',
        saveBtn:            '.save-custom-form',
        fieldLabelClass:    '.custom-form-label',
        sectionbody:        '.section-body',
        dialogContainer:    '#CustomFieldsPropsDialog',
        confirmModal:       '#ConfirmModal',
        sectionConfirmModal:'#sectionConfirmModal',
        confirmFieldSubmit:   '#confirmDeleteSubmit',
        confirmFieldCancel:   '#confirmDeleteCancel',
        archiveModal:       '#ArchiveModal',
        confirmArchiveSubmit:   '#confirmArchiveSubmit',
        confirmArchiveCancel:   '#confirmArchiveCancel',
        newPlanning:          '.new-planning-field',
        currentData:        null,
        existingFields:     {},
        planningFields:     {},
        staticFields:       {},
        disabledByDefault:  [],
        deleteFieldItem:    null,
        deleteFieldId:      null,
        archiveFieldItem:    null,
        archiveFieldId:      null,
        isRFCAllowedAccount:       options.isRFCAllowedAccount,
        isRFCFeatureEnabled:options.isRFCFeatureEnabled,
        supportPortalPath:  options.supportPortalPath,
        workspaceFields: {}
    }
    this.settings = $.extend({}, defaults, options);
    this.settings.fieldTemplate = fieldTemplate[this.settings.customFormType];
    this.listSortObject = {};
    this.fieldDialog = {};
    this.builder_data = [];
	  this.dragField 	= null;
    this.position = 1;
    this.element = null;
    this.data = $H();
    this.section_instance = {};
    this.sortSender = null;
  };
  customFieldsForm.prototype = {
    uniqId: function () {
      return Math.round(new Date().getTime() + (Math.random() * 100));
    },
    // Getting from jsonData
    feedJsonForm: function (existingFields) {
      $(existingFields).each($.proxy(function(index, dataItem){
          if (!dataItem.has_section && dataItem.field_type != "default_category") {
            this.builder_data[dataItem.id] = this.domCreation(dataItem);
          }
          else if(!dataItem.has_section && dataItem.field_type == "default_category") {
            dataItem.default_field_type = true;
            dataItem.field_type = "nested_field";
            dataItem.actual_type = "default_category";
            this.builder_data[dataItem.id] = this.domCreation(dataItem);
          }
          else if(multi_sections_enabled && dataItem.has_section && dataItem.field_options.section_present){
            this.builder_data[dataItem.id] = "";
          }else{
             this.builder_data[dataItem.id] = this.domCreation(dataItem);
          }
      }, this));
    },

    sectionJsonForm: function (existingFields) {
      $(existingFields).each($.proxy(function(index, dataItem){

        if ((multi_sections_enabled && dataItem.has_section && dataItem.field_options.section_present) || (dataItem.has_section && !multi_sections_enabled)) {
          this.builder_data[dataItem.id] = this.domCreation(dataItem);
        }

      }, this));

    },

    domCreation: function(dataItem, dom){
      var dom = dom? dom: jQuery('<li/>'),
          fieldClass = this.getFieldClass(dataItem.dom_type, dataItem.field_type),
          options = {
                      'currentData' : dataItem,
                      'fieldTemplate' : this.settings.fieldTemplate,
                      'customMessages': this.settings.customMessages
                    };

      this.addAdditionalProps(dataItem);
      data = new window[fieldClass](dom, options);
      dom.data('customfield', data);
      this.constructFieldDom(data['getProperties'](), dom);
      this.data.set(dataItem.id, data['getProperties']());
      return dom;
    },

    constructFieldDom: function(dataItem, container, cloneItem) {
      var fieldContainer = container || jQuery('<li/>');

      fieldContainer.empty()
                    .removeClass('field')
                    .addClass('custom-field')
                    .toggleClass('archived', dataItem.state === 2)
                    .toggleClass('reset-colors-in-dark-theme', dataItem.dom_type === 'content')
                    .removeAttr('style');

      fieldContainer.attr("data-id", dataItem.id);
      fieldContainer.attr('data-drag-info', dataItem.label); //Information for dragging
      if (dataItem.field_type == 'planning_field'){
        fieldContainer.attr('workspace-id', dataItem.workspace_id);
      }
      if(jQuery(container[0]).data('df')){
        dataItem.default_field_type = true;
      }
      if(dataItem.custom_form_type === 'ticket'){
        if(dataItem.has_section){
          dataItem.field_has_unarchived_sections = this.section_instance.fieldHasUnArchivedSections(dataItem.id);
        }
        if(dataItem.field_options && dataItem.field_options.section){
          //  A field within a section can be unarchived only if the corresponding parent field is unarchived
          var parentId = this.section_instance.getParentFieldId(dataItem.id), parentField = this.data.get(parentId);
          if(parentField) {
            dataItem.can_unarchive = parentField.state !== 2;
          } else {
            //  Parent Field not yet in DOM 
            dataItem.can_unarchive = this.section_instance.canUnarchiveFieldInSection(dataItem.id, this.settings.existingFields);
          }
        } else {
          //  All other fields can be unarchived if it is in archived state
          dataItem.can_unarchive = true;
        }
      }

      this.setTypefield(dataItem);
      fieldContainer.html(
          JST['itil/custom-form/template/dom_field'](dataItem, multi_sections_enabled)
        ).addClass(dataItem.dom_type);

      if(dataItem.has_section){
        var section_dom =  this.section_instance.storedSectionData(dataItem.id, dataItem.admin_choices, dataItem.label, this.builder_data);

        $.each(section_dom, function(i, element) {
          fieldContainer.find('.section-container').prepend(element);
        });
      }

      return fieldContainer;
    },

    reConstructFieldDom: function(data) {
      var dom_elements      = $(this.settings.formContainer).find('li[data-id="'+data.id + '"]'),
          no_fields_repeat  = dom_elements.length;

      //Repeated field
      for(var i=0; i < no_fields_repeat; i++ ){
        $(dom_elements[i]).find(this.settings.fieldLabelClass)
                          .first()
                          .html(data.label);

        var private_icon = $(dom_elements[i]).find('.private-symbol').first();
        (data.visible_in_portal) ? private_icon.hide() : private_icon.show();
      }

    },

    appendDom: function(existingFields,container){
      $(existingFields).each($.proxy(function(index, dataItem){

        if(!dataItem.field_options || !dataItem.field_options.section){
          $(container).append(this.builder_data[dataItem.id]);
        }

        if(dataItem.has_section && !multi_sections_enabled){
          this.section_instance.disableNewSection();
        }

        if(dataItem.has_section && multi_sections_enabled){
          this.section_instance.pushToAllFieldsWithSections(dataItem.id);
          if(dataItem.field_options.section_present){
            numSections = this.section_instance.getNumSections(dataItem.id);
            this.section_instance.pushToFieldsWithSections(dataItem.id,numSections);
          }
        }
      }, this));

    },

    addAdditionalProps: function(dataItem) {

      if(this.settings.disabledByDefault[dataItem.field_type]) {

        dataItem.disabled_customer_data = this.settings.disabledByDefault[dataItem.field_type];
      }

      if($.inArray(dataItem.field_type, this.settings.nonEditableFields) >= 0) {
        dataItem.is_editable = false;
      }

      dataItem.custom_form_type = this.settings.customFormType;
    },

    setTypefield: function(dataItem){

      switch(dataItem.dom_type) {

          case 'requester':
             dataItem.type = "text";
          break;

          case 'dropdown_blank':
          case 'nested_field':
             dataItem.type = "dropdown";
          break;

          case 'html_paragraph':
             dataItem.type = "paragraph";
          break;

          default:
             dataItem.type = dataItem.dom_type;
       }
    },

    showFieldDialog: function(element){
      this.element = element;
      var id = $(element).data("id"),
          instance = $(element).data('customfield'),
          selectedPicklistIds = {},
          properties = instance.getProperties(),
          fieldtype = properties.field_type,
          isFieldArchived = properties.state === 2;

      if ($.inArray(fieldtype, this.settings.nonEditableFields) == -1) {
        if(id && this.data.get(id).has_section)
          selectedPicklistIds = this.section_instance.selectedPicklist(id, true);
        this.fieldDialog.show(element, instance.attachEvents, selectedPicklistIds, this.settings.isRFCAllowedAccount, this.settings.isRFCFeatureEnabled, this.settings.supportPortalPath);

        if(isFieldArchived) {
          $(this.settings.dialogContainer).find('input').attr('disabled', true); //Restrict Edit in modal
        }
      }
    },

    setNewField: function(item, isClicked, isPlanning){
      if(item.data("fresh")){
        field_label   = item.text();
        type          = item.data('type');
        field_type    = item.data('fieldType');
        var fieldContainer;

        if(type) {

          var item_clone = item;

          if(isClicked) {

            item_clone = item.clone();
            if(isPlanning) {
                item_clone.removeClass('field-trigger disabled');
                $(this.settings.planningContainer).append(item_clone);
            } else{
                $(this.settings.formContainer).append(item_clone);
            }
            $('body').animate({ scrollTop:0 }, '500');
          }

          var fieldClass = this.getFieldClass(type, field_type),
              options = {
                          'fieldTemplate' : this.settings.fieldTemplate,
                          'customMessages': this.settings.customMessages
                        };

          if(jQuery(item).data('df') && this.settings.fieldTemplate.custom_form_type == "ticket"){
            this.settings.fieldTemplate.editable_in_portal = false;
            this.settings.fieldTemplate.visible_in_portal = false;
          }else if(this.settings.fieldTemplate.custom_form_type == "ticket"){
            this.settings.fieldTemplate.editable_in_portal = true;
            this.settings.fieldTemplate.visible_in_portal = true;
          }

          data = new window[fieldClass](item_clone, options);
          fieldContainer = this.constructFieldDom(data['getProperties'](), item_clone, true);
          fieldContainer.data('customfield', data);

          if(item.closest('ul').hasClass("section-body")){
            fieldContainer.data('section', true);
          }

          
        if(isClicked){
          jQuery("html, body").animate({scrollTop: (fieldContainer.position().top) + "px"});
        }
          this.showFieldDialog(fieldContainer);
        }

      }
    },

    getFieldClass: function(domtype, fieldtype) {
      if (domtype == 'dropdown' || domtype == 'dropdown_blank') {
        if(fieldtype == 'nested_field') return "CustomNestedField";
        return "CustomDropdown";
      } else if (domtype == 'nested_field') {
          return "CustomNestedField";
      }
      return "CustomField";
    },

    archiveField: function(sourceField){
      var id = sourceField.data('id');
      this.settings.archiveFieldItem = sourceField;
      this.settings.archiveFieldId = id;
      this.settings.currentData = $H(this.data.get(id));

      $(this.settings.dialogContainer).html(JST['itil/custom-form/template/archive_confirm']({
        'field_name': this.settings.currentData.get('label')
      }));
      $(this.settings.archiveModal).modal('show');
    },

    archiveFormField: function(sourceField, id){
      this.setAction(this.data.get(id), 'archive');
      this.updateFieldOnArchivalChange(sourceField, id);
    },

    unarchiveField: function(sourceField){
      var id = sourceField.data('id');
      this.setAction(this.data.get(id), 'unarchive');
      this.updateFieldOnArchivalChange(sourceField, id);
    },

    updateFieldOnArchivalChange: function(sourceField, id){
      var data = this.data.get(id);
      //  Update DOM
      this.updateFieldDom(sourceField, id);
      if(data.has_section && this.section_instance.getNumSections(data.id) > 0) {
        //  Icon for Fields inside section need to be updated again when parent is changed
        this.updateChildrenFieldDom(sourceField, id, data.state !== 2);
        //  When the parent is unarchived, section sorting needs to be refreshed to allow drag drop into it
        this.section_instance.initSectionSorting($(sourceField).find( ".section-body"));
      }
      if(data.field_options && data.field_options.section){
        //  If a field inside a section is archived/unarchived then that section's has_unarchived_section_fields and icons of children need to be updated
        if(data.state === 1) {
          //  on unarchive
          this.section_instance.onSectionFieldUnarchived(data.id);
        } else {
          //  on archive
          this.section_instance.onSectionFieldArchivedOrDeleted(data.id, this.data);
        }
        this.updateParentFieldDom(data.id);
      }
    },

    updateParentFieldDom: function(id){
      var parentId = this.section_instance.getParentFieldId(id),
        parentField = $(this.settings.formContainer).find('li[data-id="'+parentId + '"]').closest('.custom-field');
      if(parentField) {
        var icon = $(parentField).find('.archive-field').first(),
          hasUnArchived = this.section_instance.fieldHasUnArchivedSections(parentId),
          archiveEnabled = 'ficon-archive-active',
          archiveDisabled = 'ficon-archive-disabled archive-disabled';
        icon.removeClass(archiveEnabled + ' ' + archiveDisabled);
        if(hasUnArchived) {
          icon.addClass(archiveDisabled).prop('title', translate.get("cannot_archive_section"));
        } else {
          icon.addClass(archiveEnabled).prop('title', translate.get("archive"));
        }
      }
    },

    updateFieldDom: function(sourceField, id){
      var data = this.data.get(id);
      this.builder_data[id] = this.domCreation(data, sourceField);
    },

    updateChildrenFieldDom: function(parentField, parentId, canUnarchive) {
      var fields = this.section_instance.getFieldsInSection(parentId),
        unarchiveEnabled = 'ficon-reload',
        unarchiveDisabled = 'ficon-reload -strike-thru';
      for(var i = 0; i < fields.length; i++ ){
        var childId = fields[i].fieldId,
          sectionId = fields[i].sectionId,
          childField = $(parentField).find('li[data-section-id="'+sectionId + '"] li[data-id="'+childId + '"]').closest('.custom-field');
        //  Update Child DOM
        if(childField) {
          var icon = $(childField).find('.restore-field').first();
          icon.removeClass(unarchiveEnabled + ' ' + unarchiveDisabled);
          if(canUnarchive) {
            icon.addClass(unarchiveEnabled).prop('title', translate.get("restore"));
          } else {
            icon.addClass(unarchiveDisabled).prop('title', translate.get("cannot_restore_section_field"));
          }
          //  Setting value of can_unarchive so that the "Restore" button in edit popup is enabled/disabled
          var childData = this.data.get(childId);
          childData.can_unarchive = canUnarchive;
          this.data.set(childId, childData);
        }
      }
    },

    deleteField: function(sourcefield){
      var id = sourcefield.data('id');
      this.settings.deleteFieldItem = sourcefield;
      this.settings.deleteFieldId = id;
      // setting archival info as well as archival can be triggered from delete modal
      this.settings.archiveFieldItem = sourcefield;
      this.settings.archiveFieldId = id;
      this.settings.currentData = $H(this.data.get(id));

      var isDefault = /^default/.test(this.settings.currentData.get('field_type'));

      if(isDefault && this.settings.currentData.get('field_type') == 'default_ticket_type' && this.settings.currentData.get('dom_type') == 'dropdown'){
        isDefault = false;
      }

      if (this.settings.currentData.get('field_type') === 'default_ticket_type') return;

      var field_options = this.settings.currentData.get('field_options');
      if(isDefault || (this.settings.currentData.get('actual_type') == "default_category") || (field_options && field_options.section_present) || this.settings.currentData.get('disabled_global_field')){
        return;
      }

      if(this.section_instance.getNumSections(id) > 0) {
        return;
      }

      if($(sourcefield).closest('ul').hasClass('section-body')){
        //Section Field
        this.section_instance.deleteSecFieldsdialog(sourcefield, id, this.settings.currentData);
      }else{
        if(this.settings.currentData.get('custom_form_type') === 'ticket') {
          $(this.settings.dialogContainer).html(JST['itil/custom-form/template/delete_confirm']({
            canArchive: (this.settings.currentData.get('state') !== 2) && (this.settings.currentData.get('dom_type') !== 'content') && !$(sourcefield).attr('data-fresh'),
            confirmType: 'deleteNonSecField'
          }));
        } else {
          $(this.settings.dialogContainer).html(JST['itil/custom-form/template/section_confirm']({
            'confirm_type': 'deleteNonSecField'
          }));
        }
        $(this.settings.confirmModal).modal('show');
      }
      this.fieldDialog.hideDialog();
    },

    deleteFormField: function(sourcefield, id){
      if($(sourcefield).attr('data-fresh')){
        $(sourcefield).remove();
        this.data.unset(id);
      }else{
        if(this.settings.currentData.get('field_type') == 'default_ticket_type' && this.settings.currentData.get('dom_type') == 'dropdown'){
          $.ajax({
            type: "put",
            url: "/itil/templates/hide_ticket_type",
            success: function(){
              $(sourcefield).hide();
            }
          });
        }else{
          $(sourcefield).hide();
          this.setAction(this.data.get(id), "delete");
        }
      }
      if(this.settings.currentData.get('custom_form_type') === 'ticket' && this.settings.currentData.get('field_options') && this.settings.currentData.get('field_options').section){
        this.section_instance.onSectionFieldArchivedOrDeleted(id, this.data);
        this.updateParentFieldDom(id);
      }
    },

    setAction: function(obj, action){

      switch(action){

          case "update":
            if(obj.action != "create") obj.action = action;
          break;

          case "archive":
            obj.state = 2;
            obj.action = "edit"; 
          break;

          case "unarchive":
            obj.state = 1;
            obj.action = "edit"; 
          break;

          default:
            obj.action = action;
          break;
      }

    },
    
    saveCustomFields: function(ev) {
      ev.preventDefault();
      var jsonData = this.getCustomFieldJson();
      jsonData.forEach(function (data) {
        if(!data.label_changed){
          delete data.label;
        }
        delete data.label_changed;
        delete data.default_label;
        delete data.disabled_global_field;
      });
      $(this.settings.fieldValues).val(jsonData.fs_toJSON());
      this.value = $(this).data("commit");
      $(this.settings.saveBtn).prop("disabled", true);
      $(this.settings.submitForm).trigger("submit");
    },

    getCustomFieldJson: function(){
      var allfields     = $A(),
          increment     = 0,
          save_section  = false;

      var cloned_fields = $('.cloned_section_fields').find('li.custom-field');
      if(cloned_fields.length > 0){
        var form = $(this.settings.formContainer);
        _.each(cloned_fields, function(dom){
          form.append(dom);
        });    
      }  

      var elements = $(this.settings.formContainer+" li.custom-field");
      if($(this.settings.staticContainer).length > 0) {
        if(this.settings.isMSPMode) {
          // Keep fixedToStart fields at the start of the fields list
          elements = $(this.settings.staticContainer + " li.custom-field").add(elements);
        } else {
          elements.push($(this.settings.staticContainer + " li.custom-field"));
        }
      }
      if($(this.settings.workspaceContainer).length > 0) {
        var workspaceContainerElements = $(this.settings.workspaceContainer + " li.custom-field");
        (workspaceContainerElements.length > 0) && elements.push(workspaceContainerElements);
      }
      if(this.settings.customFormType == "change") {
        $(this.settings.planningContainer + " li.custom-field").each(function() {
          elements.push(this);
        });
      }
      
      elements.each($.proxy(function(index, domLi){
        var id                = $(domLi).data("id"),
            fresh_field       = $(domLi).attr('data-fresh') ? true : false,
            can_push          = this.data.get(id).canpush,
            data              = $.extend({},this.data.get(id)),
            form_type         = data.custom_form_type;

        if(typeof can_push === 'undefined'){ //Checking Repeated Fields

          this.data.get(id).canpush = true;
          if(data.has_section) save_section = true;

          if(data.has_section && typeof data.field_options.section_present === 'undefined'){
            sectionsLength = this.section_instance.getNumSections(id);
            if (sectionsLength > 0) data.field_options["section_present"] = true;
          }

          data = $.extend(true, data, {fresh_field: fresh_field});
          var isStaticField = data.position === 0;

          if(data && data.custom_form_type == 'ticket' && !data.action && !isStaticField){
            // limiting a field's attributes if they are not updated and only proceeding further with its position
            data = this.sanitizedPostData(data);
          }

          data = this.findFieldPosition(data, domLi);
          this.deletePostData(data);

          // limiting the fields which are not updated
          if(form_type === 'ticket' && !data.action && !isStaticField) return;

            allfields.push(data);
            delete allfields[increment].canpush;
          increment = increment + 1;
        }

      }, this) );

      if(save_section) this.section_instance.saveSection();
      return allfields;
    },
    sanitizedPostData: function(data) {
      var field_data = $H({
          id: data.id,
          position: data.position,
          custom_form_type: data.custom_form_type,
          field_options: data.field_options,
      });

      return field_data.toObject();
    },
    findFieldPosition: function(data, domLi){
      if( data.position != this.position && data.action != 'delete' && !_.include(["default_change_reason", "default_change_impact", "default_change_plan", "default_backout_plan", "planning_field", "default_change_window", 'default_workspace'], data.field_type) ) {
        data.position = this.position;
        if(!data.action && data.custom_form_type == 'ticket') data.update_position = true; //only update position in ticket fields
        if(!data.fresh_field) data.action = 'edit';
      }
      this.position = ( data.action == 'delete') ? this.position : this.position + 1;
      return data;
    },

    deletePostData: function(data) {
      data.custom_field_choices_attributes = data.admin_choices;
      if(data.fresh_field) delete data.id;
      if(data.field_options){
        if( !data.field_options.section ) delete data.field_options.section;
        if(data.field_options.length < 1) delete data.field_options;
      }
      if(data.column_name == 'default') {
        delete data.custom_field_choices_attributes;
      }

      //json manipulation for handling default category use cases
      if(data.default_field_type == true){
        data.field_type = "default_category";
        data.name = "category";

        var dftree = new NestedField("");
        dftree.readData(df_categories);
        dftree.parseString(dftree.toString());
        if(!(dftree.third_level || data.level_three_present) && data.levels[1] != undefined && data.custom_form_type == 'ticket'){
          //pop handled only for ticket 
          data.levels.pop();
        }

        if(data.custom_form_type != 'ticket' && data.levels[1] != undefined){
          //always level 3 data are removed as no level change data is sent for problem,change,release
          data.levels.pop();
        }

        if((data.levels[0].id == null) && dftree.third_level && data.levels[1] == undefined && data.custom_form_type == "ticket"){
          var level3 = {
            label           : 'Item',
            label_in_portal : 'Item',
            description     : '',
            level           : 3,
            id              : null,
            position        : 1,
            type            : 'dropdown',
            action          : 'create'
          }
          data.levels[1] = level3;
        }

        if(dftree.third_level && level_change_data != null){
          if(data.levels[1]){
              if(data.levels[1].id == null || data.levels[1].id != null){
                data.levels[1].action = "edit";
                data.levels[1].id = level_change_data.id;
              }
          }
        }

        dftree = null;
        if(data.levels[0]) data.levels[0].name = "sub_category";
        if(data.levels[1]) data.levels[1].name = "item_category";
        if(data.levels[0].action == "edit" && data.action == "edit"){
          if(data.levels[1]) data.levels[1].action = "edit";
        }
      }

      if (data.custom_form_type != 'ticket' && data.custom_form_type != 'change'){
        delete data.visible_in_portal;
        if(data.levels){
          if(data.levels[0]) delete data.levels[0].label_in_portal;
          if(data.levels[1]) delete data.levels[1].label_in_portal;
        }  
      }

      delete data.default_field_type;
      delete data.actual_type;
      delete data.admin_choices;
      delete data.fresh_field
      delete data.dom_type;
      delete data.validate_using_regex;
      delete data.disabled_customer_data;
      delete data.custom_form_type;
      delete data.is_editable;
      delete data.has_section;
      return data;
    },

    initializeDragDropSortElements: function() {

      $(this.settings.customFieldsWrapper).find('.field')
        .draggable({
          connectToSortable: this.settings.formContainer,
          helper: function() {
            var clone = $(this).clone();
            clone.find('.dom-icon').removeAttr('title').removeAttr('data-original-title').removeClass('tooltip');
            return clone;
          },
          stack:  this.settings.customFieldsWrapper + " li",
          revert: "invalid",
          appendTo: 'body',
          stop: $.proxy(function( event, ui ) {
            $(this.settings.formContainer).removeClass('sort-started');
            $('.default-error-wrap').hide();
          },this)
      });
      this.initSortableElements();
      if(this.settings.customFormType == "ticket"){
        this.section_instance.initSectionSorting( $('.section-container').find( this.settings.sectionbody ));
        this.section_instance.sortEventsBind();        
      }
    },

    initSortableElements: function () {
        $(this.settings.formContainer).smoothSort({
          revert: true,
          distance: 5,
          cancel: ".archived",
          start: $.proxy(function (ev, ui) {
            this.sortSender	= ui.item.parents().first();
  		  		if (!ui.item.data('fresh'))	this.dragField = ui.item;
          }, this),
  		    sort: $.proxy(function (ev, ui) {
            // handle default category
            if(ui.item.data('df')){
              this.section_instance.customDoWhileDrag();
            }

    				if (this.dragField !== null) {
            	this.section_instance.doWhileDrag(this.data.get(this.dragField.data('id')));
    				}
            if (this.dragField === null && this.settings.customFormType === 'ticket') {
              //  Handle new fields being dropped into archived sections
            	this.section_instance.doWhileDragForNewField();
    				}
          }, this),
          stop: $.proxy(function (ev, ui) {
            // handle default category
            if(ui.item.data('df') && ui.item.parent().is('.section-body')){
                ui.item.remove();
                var placeholder = $('.ui-sortable-placeholder');
                $('.default-error-wrap').hide();
                placeholder.removeClass('default-field-error');
                return false;
            }
            if (this.dragField !== null) {
              const draggedFieldData = this.data.get(this.dragField.data('id'));
              if(draggedFieldData &&  draggedFieldData.custom_form_type === 'ticket' && draggedFieldData.field_options && draggedFieldData.field_options.section){
                //  When a field is dropped into a section, the parent field's archive icon should be disabled
                this.section_instance.onSectionFieldUnarchived(draggedFieldData.id);
                this.updateParentFieldDom(draggedFieldData.id);
              }
            }
            if (this.dragField === null && this.settings.customFormType === 'ticket') {
              //  Handle new fields dropped into archived sections
              var currentField = ui.item.parents('li');
              if (ui.item.parent().is('.section-body') && currentField.parents('.custom-field').hasClass('archived')) {
                ui.item.remove();
                return false;
              }
            }
    				this.setNewField(ui.item);
    				this.dragField = null; //Reset
  				  $('.default-error-wrap').hide();
          }, this)
        });
    },
    initialize: function () {
      // Populating fields
      this.section_instance = new customSections({
        builder_instance:   this,
        formContainer:      this.settings.formContainer,
        secCurrentData:     this.settings.customSection
      });
      var container = this.settings.formContainer+', '+this.settings.staticContainer+', '+this.settings.planningContainer+', '+this.settings.workspaceContainer;
      this.feedJsonForm(this.settings.existingFields);
      this.sectionJsonForm(this.settings.existingFields);
      this.appendDom(this.settings.existingFields,this.settings.formContainer);
      if($(this.settings.staticContainer).length > 0) {
          this.feedJsonForm(this.settings.staticFields);
          this.appendDom(this.settings.staticFields, this.settings.staticContainer);
      }

      if($(this.settings.workspaceContainer).length > 0) {
          this.feedJsonForm(this.settings.workspaceFields);
          this.appendDom(this.settings.workspaceFields, this.settings.workspaceContainer);
      }

      if(this.settings.customFormType == "change") {
        this.feedJsonForm(this.settings.planningFields);
        this.appendDom(this.settings.planningFields, this.settings.planningContainer);
      }

      if (multi_sections_enabled){
        this.section_instance.setNewSection("load");
      } 
      this.initializeDragDropSortElements();

      //Adding New fields
      $(document).on('click.custom-fields', this.settings.customFieldItem, $.proxy(function(e) {
        if(e.target.className.split(' ')[1] != "ficon-edit"){
          this.setNewField($(e.currentTarget), true);
          return false;
        }
      }, this) );

      $(document).on('click.custom_planning_form', this.settings.newPlanning, $.proxy(function(e) {
          this.setNewField($(e.currentTarget), true, true);
          return false;
      }, this) );

      $(container).on('mouseover', 'li.custom-field', $.proxy(function(e) {
        if(!$(container).hasClass('sort-started')){
            addSectionDisabledClass = $(e.currentTarget).find('.add-section-disabled');
            secInfo = addSectionDisabledClass.length ? 'js_translations.max_sec_info' : 'js_translations.add_section';
            $(e.currentTarget).find('.add-section-button').attr('title', I18n.t(secInfo));
            $(e.currentTarget).find('.add-section').first().show();
            $(e.currentTarget).find('.options-wrapper').first().show();
          }
      }, this));

      $(container).on('mouseout', 'li.custom-field', function(e) {
          $( this ).find('.options-wrapper').first().hide();
          $( this ).find('.add-section').first().hide();
      });

      $(this.settings.workspaceContainer).off('click');

      $(container).on('click', '.custom-field', $.proxy(function(e) {
        if(!$(e.currentTarget).hasClass('ui-sortable-helper') && !$(e.currentTarget).parent().hasClass('sort-started')) { // to ignore if its being dragged
          this.showFieldDialog($(e.currentTarget));
        }
        return false;
      }, this));

      //  Archive Field
      $(this.settings.formContainer+', '+this.settings.planningContainer).on('click', '.archive-field', $.proxy(function(e) {
        e.stopPropagation();
        var currentTarget = e.currentTarget;
        if(currentTarget.classList.contains('archive-disabled')) {
          return;
        }
        this.archiveField($(currentTarget).closest('.custom-field'));
        return false;
      }, this));

      $(document).on('click', this.settings.confirmArchiveSubmit, $.proxy(function (e) {
        e.stopPropagation();
        this.archiveFormField(this.settings.archiveFieldItem, this.settings.archiveFieldId);
        this.settings.archiveFieldItem = null;
        this.settings.archiveField = null;
        $('.options-wrapper').hide();
        $(this.settings.archiveModal).modal('hide');
        // Adding here as delete modal can also trigger archival
        $(this.settings.confirmModal).modal('hide');
        $(this.settings.sectionConfirmModal).modal('hide');
        
        $('.twipsy :visible').hide();
      }, this));

      $(document).keypress(this.settings.archiveModal, $.proxy(function(e) {
        e.stopPropagation();
        var keyCode = e.which || e.keyCode || e.charCode;
        if(keyCode == 13) {
          $(this.settings.confirmArchiveSubmit).click();
        }
      }, this));

      $(document).on('click', this.settings.confirmArchiveCancel, $.proxy(function(e) {
        e.stopPropagation();
        $(this.settings.archiveModal).modal('hide');
      },this));

      //  Unarchive (Restore) Field
      $(this.settings.formContainer + ',' + this.settings.planningContainer + ',' + this.settings.dialogContainer).on('click', '.restore-field', $.proxy(function(e) {
        e.stopPropagation();
        var currentTarget = e.currentTarget,
          field = $(currentTarget).closest('.custom-field'); // handles restore form list and edit modal

          if(!field.length) {
            field = this.element;
          }

        if(currentTarget.classList.contains('-strike-thru')) {
          return;
        }

        this.unarchiveField(field);

        $('.options-wrapper').hide(); //UI Fix
        $('.twipsy :visible').hide(); // tooltip fix
        this.fieldDialog.hideDialog();

        return false;
      }, this));

      //Delete Field
      $(this.settings.formContainer+', '+this.settings.planningContainer).on('click', '.delete-field', $.proxy(function(e) {
        e.stopPropagation();
        this.deleteField($(e.currentTarget).closest('.custom-field'));
        return false;
      }, this));

      $(document).on('click', this.settings.confirmFieldSubmit, $.proxy(function (e) {
        e.stopPropagation();
        this.deleteFormField(this.settings.deleteFieldItem, this.settings.deleteFieldId);
        this.settings.deleteFieldItem = null;
        this.settings.deleteField = null;
        $('.options-wrapper').hide(); //UI Fix
        $(this.settings.confirmModal).modal('hide');
        $('.twipsy :visible').hide(); // tooltip fix

      }, this));

      $(document).keypress(this.settings.confirmModal, $.proxy(function(e) {
        e.stopPropagation();
        var keyCode = e.which || e.keyCode || e.charCode;
        if(keyCode == 13) {
          $(this.settings.confirmFieldSubmit).click();
        }
      }, this));

      $(document).on('click', this.settings.confirmFieldCancel, $.proxy(function(e) {

        e.stopPropagation();
        $(this.settings.confirmModal).modal('hide');

      },this));

      //Save Form
      $(this.settings.saveBtn).on('click', $.proxy(function(e) {
          this.saveCustomFields(e);
          return false;
      }, this) );

      $(document).on('show', '.custom-fields-props-dialog.modal', function () {
        setTimeout(function(){
          $('.modal-body input[type=text]:visible:enabled:first').select().focus();
        },500)
      });

      $(document).on('hide', '.custom-fields-props-dialog.modal', function () {
        // This peace of code is required as redactor sub modal sets overflow of body as hidden if redactor is invoked inside a modal
        if($(this).hasClass('custom_content')) {
          $('body').css('overflow','');
        }
      });

      //Form Submit
      //It will trigger for editing fields
      $(document).off('customDataChange');
      $(document).on('customDataChange', $.proxy(function(ev, data){
        var vElement = $(this.element);
        var fieldsToEscapeChar = ['helptext', 'placeholder', 'level2_placeholder', 'level3_placeholder'];
        if(!data.id){  //New Field
          data.id = this.uniqId();
          if(vElement.data('section')){
            if(!data.field_options) data.field_options = {}
            data.field_options['section'] = true;
            this.section_instance.newSectionFields(data, vElement);
            if(data.custom_form_type === 'ticket' && data.field_options && data.field_options.section){
              //  When a NEW field is dropped into a section, the parent field's archive icon should be disabled
              this.section_instance.onSectionFieldUnarchived(data.id);
              this.updateParentFieldDom(data.id);
            }
          }
          this.builder_data[data.id] = this.constructFieldDom(data, vElement);
        }else{ //Edit Field
          numSections = this.section_instance.getNumSections(data.id)
          if((data.has_section && numSections > 0)|| (data.field_type == 'default_priority'&&data.custom_form_type!='change') || 
                data.field_type == "default_agent" || data.field_type == "default_group" || 
                data.field_type == "default_product"){
              this.reConstructFieldDom(data);
          }else{
            var parent_dom = vElement.parents('li:first')
            if(parent_dom.hasClass('section')){

              if(!data.field_options) data.field_options = {}
              data.field_options['section'] = true;

              if(vElement.attr('data-fresh')) //Update Label for new Section Fields
                this.section_instance.updateSectionFields(data, parent_dom);
            }
            this.builder_data[data.id] = this.constructFieldDom(data, vElement);
          }
        }
        fieldsToEscapeChar.forEach(function(field){
          if(data[field]) {
            data[field] = escapeHtml(data[field]);
          }
        })
        this.data.set(data.id, data);
        return false;

      }, this) );

      this.fieldDialog = new CustomFieldDialog();
    }
  };

})(jQuery);
