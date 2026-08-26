(function ($) {
  window.ClientFieldsForm = function (options) {
    this.setFieldsFromData = function setFieldsFromData() {
      var workspace_form_fields = options.getRequestData.workspace_form_fields;
      this.formData = {
        clientFields: workspace_form_fields[0] ? workspace_form_fields[0].fields : [],
        emailDomainFields: workspace_form_fields[1] ? workspace_form_fields[1].fields : [],
        primaryContactFields: workspace_form_fields[2] ? workspace_form_fields[2].fields : []
      }
    }

    this.formData = {};
    this.setFieldsFromData();

    this.saveButton = options.saveButton;
    this.saveApiUrl = options.saveApiUrl;
    this.formContainer = options.formContainer;
    this.fieldsMaxCount = options.fieldsMaxCount;
    this.show_field_limit = options.show_field_limit;
    this.getRequestData = JSON.parse(JSON.stringify(options.getRequestData));

    this.clientFields = this.formData.clientFields;
    this.emailDomainFields = this.formData.emailDomainFields;
    this.primaryContactFields = this.formData.primaryContactFields;

    this.fieldGroupInstances = {
      clients: [],
    };

    this.customFormData = [];
    // backend constants
    this.custom_field_type_map = options.custom_field_type_map;
    this.custom_field_type_map_inverse = options.custom_field_type_map_inverse;

    this.container = $("#admin-client-fields");
    this.fieldTemplate = {
      label: "",
      custom: true,
      placeholder: "",
      required: false,
      field_options: {
        content_name: "",
      },
      visible: true,
      id: null,
      choices: [],
      levels: [],
      action: "create", // delete || edit || create
    };
  };

  ClientFieldsForm.prototype = {
    init: function () {
      this.renderFieldGroups();
      this.formSubmitInit();
    },
    getOrderdFieldGroups: function() {
      var self = this;
      var workspace_form_fields = self.getRequestData.workspace_form_fields;
      var orderedFieldGroups = [];
      for(let i=1; i<=3; i++) {
        orderedFieldGroups.push({
          id: i,
          default: true,
          edit_access_role_ids: [],
          edit_access_roles: [],
          label: workspace_form_fields[i-1].label,
          name: workspace_form_fields[i-1].name,
          view_access_role_ids: [],
          view_access_roles: [],
          visibility: 1,
        })
      }
      return orderedFieldGroups;
    },
    renderFieldGroups: function () {
      // client fields
      var self = this;
      var orderedFieldGroups = self.getOrderdFieldGroups();
      var formName = "clients";
      var fields = {
        0: this.clientFields,
        1: this.emailDomainFields,
        2: this.primaryContactFields
      };

      orderedFieldGroups[1].unsortableFields = true;
      orderedFieldGroups[2].unsortableFields = true;

      var fieldGroupsHtml = HBSUtils.getTemplate(
        "client_fields/field_groups_list"
      )({
        fieldGroups: orderedFieldGroups,
        formName: formName,
        formId: formName + "_custom_field",
      });
      var $fieldGroupsContainer = jQuery("#field-groups-container-" + formName);
      $fieldGroupsContainer.html(fieldGroupsHtml);

      var $fieldsContainer, fieldsContainerData, fgFieldsContainerId;
      var $fieldGroups = $fieldGroupsContainer
        .find("> ul li.fg-container");

      for (var i = 2; i >= 0; i--) {
        var index = i;
        var fieldGroup = $fieldGroups[index];
        $fieldsContainer = jQuery(fieldGroup).find(
          ".fg-fields-container-" + formName
        );
        fieldsContainerData = jQuery(fieldGroup).data("fg-info");
        fgFieldsContainerId = $fieldsContainer.attr("id");
        isForceDisableFields = index > 1;
        isAttachCommonEvents = index === 0;
        self.initFormBuilder(
          fields[index] || [],
          formName,
          fgFieldsContainerId,
          isForceDisableFields,
          isAttachCommonEvents
        );
      }
    },
    initFormBuilder: function (
      field_options,
      fName,
      fgFieldsContainerId,
      isForceDisableFields,
      isAttachCommonEvents
    ) {
      var customFieldOptions = this.getCustomFieldOptions(
        fName,
        fgFieldsContainerId
      );
      this.genericFormBuilder(field_options, customFieldOptions);
      this.initGenericCustomFields(fName, fgFieldsContainerId, {
        fieldMap: this.custom_field_type_map,
        fieldMapInverse: this.custom_field_type_map_inverse,
        customFieldOptions: customFieldOptions,
        isForceDisableFields: isForceDisableFields,
        isAttachCommonEvents: isAttachCommonEvents
      });
    },
    getCustomFieldOptions: function (fName, containerId) {
      return {
        parent_div_class: "",
        main_element_type: "li",
        label_class: "",
        label_parent_class: "",
        element_class: "",
        element_parent_class: "",
        container: "#" + containerId,
        form_name: fName,
        options_wrapper: true,
        drag_drop_field: true,
        dependent_hide: true,
        enabled: false,
        replace_container: false,
        level: 1,
        dropdown_blank: false,
        ignore_required: true,
      };
    },
    genericFormBuilder: function (fields, customFieldOptions) {
      var self = this;
      var field_options;
      jQuery.each(fields, function (index, field) {
        jQuery.extend(true, field, {
          custom_dom_type: "custom_" + field.dom_type,
        });
        field_options =
          typeof field.field_options === "object"
            ? field.field_options
            : JSON.parse(field.field_options);
        field.field_options = field_options;
        clients_generic_form_builder.init_cf(
          field,
          self.custom_field_type_map,
          customFieldOptions,
          ""
        );
      });
    },
    initGenericCustomFields: function (
      formName,
      fgFieldsContainerId,
      { fieldMap, fieldMapInverse, customFieldOptions, isForceDisableFields, isAttachCommonEvents }
    ) {
      var displayContainerSelector = "#" + fgFieldsContainerId;
      var displayContainer = $(displayContainerSelector);
      var custom_fields_init_data = {
        formContainer: $("form#updateform_" + formName),
        dialogContainer: $("div#NewCustomFieldsDialog_" + formName),
        propertiesContainer: $("#ItemFieldProperties_" + formName),
        displayContainer: displayContainer,
        displayContainerSelector: displayContainerSelector,
        fieldTemplate: this.fieldTemplate,
        custom_field_options: customFieldOptions,
        custom_field_type_map: fieldMap,
        custom_field_type_map_inverse: fieldMapInverse,
        custom_fields_container_class: ".fg-fields-container-" + formName,
        // sortingConfirmModal: this.fieldSortAcrossGroupConfirmModal.bind(this),
        checkFieldCountCallBack: this.checkFieldCountCallBack.bind(this),
        isForceDisableFields: isForceDisableFields,
        fieldsMaxCount: this.fieldsMaxCount,
        show_field_limit: this.show_field_limit,
        isAttachCommonEvents: isAttachCommonEvents,
      };
      var genericCustomFields = new GenericCustomFields(
        custom_fields_init_data
      );
      var detachPropertiesPopupEvents =
        this.fieldGroupInstances[formName].length === 0;
      genericCustomFields.init(detachPropertiesPopupEvents);
      this.fieldGroupInstances[formName].push(genericCustomFields);
    },
    checkFieldCountCallBack: function ($displayContainer) {
      var $fieldGroup = $displayContainer.closest("li.fg-container");
      var fieldGroupData = $fieldGroup.data("fg-info");
      var fieldGroupFields = $displayContainer
        .find("> li")
        .filter(function (index, li) {
          return jQuery(li).css("display") != "none";
        });
      if (!fieldGroupData.default) {
        if (fieldGroupFields.length === 0) {
          $fieldGroup
            .addClass("unsortable")
            .find(".ficon-reorder1")
            .addClass("disabled")
            .removeAttr('data-original-title')
            .attr("title", I18n.t("js_translations.user_field_groups.group_can_not_reorderd"));
        } else {
          $fieldGroup
            .removeClass("unsortable")
            .find(".ficon-reorder1")
            .removeClass("disabled")
            .removeAttr('data-original-title')
            .attr("title", I18n.t("js_translations.workflows.reorder.label"));
        }
      }
    },
    formSubmitInit: function () {
      var self = this;
      $(document)
        .off(".DYNAMIC_FORM_FIELDS")
        .on("click.DYNAMIC_FORM_FIELDS", self.saveButton, function (e) {
          e.preventDefault();
				  $(self.saveButton).addClass('disabled');
          var $form;
          $form = self.formContainer;
          var $clientForm = $("#fg-fields-container-clients-1");
          var $emailDomainForm = $("#fg-fields-container-clients-2");
          var jsonDataForClientForm = self.fieldGroupInstances.clients[0] ? self.fieldGroupInstances.clients[0].getCustomFieldJson(0, $clientForm, []) : [];
          var jsonDataForEmailDomainForm = self.fieldGroupInstances.clients[1] ? self.fieldGroupInstances.clients[1].getCustomFieldJson(1, $emailDomainForm, []) : [];
          var combinedJsonData = jsonDataForClientForm.concat(jsonDataForEmailDomainForm);
          $.each(combinedJsonData, function(i, field) {
            if(field.hasOwnProperty('custom') && field.custom) {
              var field_type = field.field_type
              if(field_type === 'custom_text' || field_type === 'custom_paragraph' || field_type === 'custom_url') {
                field['column_type_blob'] = true;
              }
              if(field_type === 'custom_date_time') {
                field['type'] = self.custom_field_type_map_inverse["custom_date"];
              }
            }
          });
          $form.find("#field_values").val(combinedJsonData.fs_toJSON());
          if($form.valid()) {
            var payload = {};
            payload.workspace_form_field = self.getRequestData.workspace_form_fields;
            payload.workspace_form_field[0].fields = jsonDataForClientForm;
            payload.workspace_form_field[1].fields = jsonDataForEmailDomainForm;
            privateApiAjax({
              url: self.saveApiUrl,
              type: 'put',
              dataType: 'json',
              data: ItilUtil.protoJSONStringify(payload),
              contentType: 'application/json',
              success: function(data) {
                toastr.success(I18n.t("js_translations.client_fields.update.success"));
                location.reload(true);
              },
              error: function (data) {
                err_msg = JSON.parse(data.responseText).message.error_msg;
                toastr.error(err_msg);
                $(self.saveButton).removeClass('disabled');
              }
            })
          }
        });
    },
  };
})(window.jQuery);
