var placeholderFieldTypeMap = {
  "text": 1001,
  "dropdown": 1003,
  "lookup": 501,
  "date_time": 1001,
  "checkbox": 1006,
  "paragraph": 1008,
  "number": 1004,
  "decimal": 1010,
};

var LOCATION_DATA_SOURCE = 1;
var REQUESTERS_DATA_SOURCE = 2;
var AGENTS_DATA_SOURCE = 3;
var ALL_USERS_DATA_SOURCE = 5;
var ALL_USERS_SUPPORTED_DATA_SOURCES = [ REQUESTERS_DATA_SOURCE, AGENTS_DATA_SOURCE, ALL_USERS_DATA_SOURCE];

var TEXT_MAX_LENGTH = 350;
var placeholderButtonSupportedFields = ['text', 'date_time', 'lookup', 'paragraph', 'number', 'decimal'];

var dataTypeI18nKey = 'js_translations.common.data_type';

var dataTypesI18nMap = {
  text: I18n.t(dataTypeI18nKey + '.text'),
  date_time: I18n.t(dataTypeI18nKey + '.date'),
  paragraph: I18n.t(dataTypeI18nKey + '.paragraph'),
  number: I18n.t(dataTypeI18nKey + '.numeric'),
  decimal: I18n.t(dataTypeI18nKey + '.decimal'),
  checkbox: I18n.t(dataTypeI18nKey + '.checkbox'),
  dropdown: I18n.t(dataTypeI18nKey + '.dropdown'),
  lookup: I18n.t(dataTypeI18nKey + '.dropdown')
};

var placeholderMappingFieldsTypeMap;

// Helper function to check if a value is empty or blank
function isEmptyOrBlank(value) {
  if (value === null || value === undefined) return true;
  if (typeof value === 'string') return !value.trim();
  return false;
}

function showHideChecklistImpactInfoBanner() {
  var isAutoGenDocumentEnabled = jQuery('#catalog_item_auto_gen_document').is(':checked');
  var $checklistImpactInfoBanner = jQuery('#checklist-impact-info-banner');
  if($checklistImpactInfoBanner.length) {
    $checklistImpactInfoBanner.toggleClass('hide', !(agentChecklistEnabled && isAutoGenDocumentEnabled));
  }
}

// show auto gen toggle on submit, disable if all fields are not mapped
function autoDocGenField(mapInupts, signatureList = [], currentlySavedDocTemplate) {
  if(docListViewEnabled) {
    var emptyMapping = currentlySavedDocTemplate.form.fields.some(function(field) {
      var value = mapInupts[field.name].value;
      return field.required && isEmptyOrBlank(value);
    });
  } else {
    var emptyMapping = Object.values(mapInupts || {}).some(function(phData) {
      var fieldValue = phData[0];
      var isFieldMandatory = phData[1];
      return isFieldMandatory && (!fieldValue || fieldValue.fs_blank());
    });
  }

  // If the document has signature fields and if any of the signee name or email is empty we disable autosend
  var emptySignatureMapping = signatureList.length && signatureList.some(sign => (!sign.signeeName || !sign.signeeEmail));
  var disableField = emptyMapping || !!emptySignatureMapping;
  var autoGenElem = jQuery('#auto-generate-document');
  autoGenElem.removeClass('hide');
  autoGenElem.find("input[type='checkbox']").attr('disabled', disableField);
  var toggleEl = autoGenElem.find('#auto-generate-document-toggle');
  if(disableField) {
    autoGenElem.find('.toggle-button').addClass('disabled');
    jQuery('#catalog_item_auto_gen_document').prop('checked', false).trigger('change'); // Will add toggle-disabled class to the toggle button
    if (signatureList.length) {
      toggleEl.removeClass('tooltip').addClass('show-custom-mapping-tooltip');
    } else {
      toggleEl.addClass('tooltip').removeClass('show-custom-mapping-tooltip');
    }
  } else {
    autoGenElem.find('.toggle-button').removeClass('toggle-disabled disabled');
    toggleEl.removeClass('tooltip show-custom-mapping-tooltip');
    jQuery('#auto-gen-doc-mapping-tooltip-source').removeClass('is-visible');
  }
}


/*
  This function returns an object, which maps each placeholder name to its field type and optional data source.
  Example:
  {
    "{{ticket.requester.name}}": { field_type: "lookup", data_source: "5" },
    "{{ticket.due_by_time}}": { field_type: "date_time" },
  }
*/
function extractPlaceholdersFieldTypeMap(ph) {
  var result = {};

  function traverse(phData) {
    var i, key, item, config;

    // Ignore primitives early
    if (!phData || typeof phData !== "object") {
      return;
    }

    if (Array.isArray(phData)) {
      for (i = 0; i < phData.length; i++) {
        item = phData[i];

        if (
          Array.isArray(item) &&
          item[4] &&
          typeof item[4] === "object"
        ) {
          config = item[4];

          result[item[0]] = {
            field_type: config.field_type
          };

          if (config.data_source) {
            result[item[0]].data_source = config.data_source;
          }

          // Recurse only into nested placeholders
          if (Array.isArray(config.nested)) {
            traverse(config.nested);
          }
        }
      }
      return;
    }

    for (key in phData) {
      traverse(phData[key]);
    }
  }

  traverse(ph);
  return result;
}

function constructPlaceholderFieldsFormObject(actualFields, isReadableMappingContainer) {
  var formServFields = [];
  var fieldType;

  actualFields.forEach(function(field) {
    if(isReadableMappingContainer) {
      // Render number and decimal fields as text fields in readable mapping container, so that the field won't be validated on form submit
      fieldType = ['number', 'decimal'].includes(field.type) ? placeholderFieldTypeMap['text'] : placeholderFieldTypeMap[field.type];
    } else {
      fieldType = placeholderFieldTypeMap[field.type];
    }

    var formServField = {
      id: field.id,
      label: field.label,
      name: field.name,
      type: fieldType,
      custom: true,
      editable: true,
      required: false,
      field_options: field.field_options || {},
      choices: field.choices || [],
      placeholder: ''
    }; 
    formServFields.push(formServField);
  });

  return formServFields;
}

function renderPlaceholderFields(documentTemplateInfo, container, addhiddenFields, fieldsValue, mapInupts) {
  var actualFields = documentTemplateInfo.form.fields;
  var isReadableMappingContainer = container === '#doc-view-mapper';
  var formServFields = constructPlaceholderFieldsFormObject(actualFields, isReadableMappingContainer);
  jQuery.each(formServFields, function(index, field){
    var isDateField = actualFields[index].type === 'date_time';
    var custom_field_options = {
      parent_div_class: "placeholder-field-container",
      main_element_type: "div",
      label_class: "",
      label_parent_class: "",
      element_class: "",
      element_parent_class: "",
      container: container + ' #field-mapping-'+index+' .ph-field',
      options_wrapper: false,
      drag_drop_field: false,
      dependent_hide: false,
      enabled: true,
      dropdown_blank: true,
      send_autocomplete_call: true,
      location_lf_options: locationLfOptions,
      module: 'document_template',
      template_id: documentTemplateInfo.id
    };
    if(isDateField) {
      field.placeholder = getDateFormat('datetime_placeholder');
    }
    generic_form_builder.init_cf(field, catalog_field_type_map, custom_field_options, fieldsValue || '');

    if(addhiddenFields) {
      if(isDateField) {
        var dateField = {
          "id": field.id + index,
          "label": "",
          "name": "date_field_" + index,
          "required": false,
          "type": 1018,
          "field_options": {
            "date_only": "true"
          }
        };
        // Create hidden date field for date_time field
        generic_form_builder.init_cf(dateField, catalog_field_type_map, custom_field_options, '');
        jQuery(container + ' #field-mapping-'+index +' .datepair.date').datepicker({ dateFormat: account_date_format });

        // Show date clear button if date field has value
        if(fieldsValue && fieldsValue[field.name]) {
          jQuery(container + ' #field-mapping-'+index +' .date-clear-btn').removeClass('hide');
        }
      }
      var isLookupField = actualFields[index].type === 'lookup';
      if(isLookupField) {
        var textField = {
          "id": field.id + index,
          "label": "",
          "name": "lookup_text_field" + index,
          "required": false,
          "type": 1001,
          "field_options": field.field_options
        };
        // Create hidden text field for lookup field
        generic_form_builder.init_cf(textField, catalog_field_type_map, custom_field_options, '');
      }
    }
    // Add relative day data to the date input field
    if(isDateField && mapInupts && mapInupts[field.name] && mapInupts[field.name].meta) {
      var $dateInputField = jQuery(container + ' #field-mapping-'+index +' .placeholder-field-container.text input.text');
      var metaData = mapInupts[field.name].meta;
      var relativeDayData = {
        days: metaData.days,
        operator: metaData.operator,
        placeholderName: mapInupts[field.name].value
      };
      $dateInputField.data('relative-day', relativeDayData);
      showRelativeDayInfo($dateInputField.closest('.ph-input-wrapper'), relativeDayData);
    }
  });
}

function showRelativeDayInfo(phInputWrapper, relativeDayData) {
  phInputWrapper.find('.relative-day-info-container')
  .html(
    I18n.t('js_translations.common.'+(relativeDayData.days == 1 ? 'relative_day_info' : 'relative_days_info'), {
      days: relativeDayData.days,
      operator: relativeDayData.operator == 'before' ? I18n.t('js_translations.common.before') : I18n.t('js_translations.common.after'),
      placeholder_name: relativeDayData.placeholderName 
    }
  )).removeClass('hide');
}

function getFieldNameValueMapping(fieldValues) {
  var fieldNameValueMapping = {};
  Object.keys(fieldValues).forEach(function(key) {
    if(fieldValues[key].type === 'lookup') {
      fieldNameValueMapping[key] = {
        id: fieldValues[key].id ? fieldValues[key].id : (fieldValues[key].value ? '-1' : ''), // -1 is used to indicate the value of lookup is from placeholder
        name: fieldValues[key].value
      };
    } else {
      fieldNameValueMapping[key] = fieldValues[key].value;
    }
  });
  return fieldNameValueMapping;
}

function alterFieldValueBasedOnValidation(fieldsValueMap, fieldErrorMap, fields) {
  Object.keys(fieldsValueMap).forEach(function(fieldName) {
    var field = fields.find(field => field.name === fieldName);
    if(!fieldErrorMap[fieldName].isValid) {
      fieldsValueMap[fieldName] = '';
    } else if(field.type !== 'lookup' && (fieldsValueMap[fieldName] && (typeof fieldsValueMap[fieldName] === 'object'))) {
      // Lookup field value is an object, so we need to get the name from the object (which contains value) if current field type is not lookup
      fieldsValueMap[fieldName] = fieldsValueMap[fieldName].name;
    }
  });
}

function getFieldValidationMap(fields, fieldMapping) {
  var fieldErrorMap = {};
  var STATIC_TEXT_REGEX = /^(?!.*\{\{[^}]+\}\}).*$/;
  var STATIC_TEXT_AROUND_PLACEHOLDERS_REGEX = /.+\{\{[^}]+\}\}.+|^\{\{[^}]+\}\}.+|.+\{\{[^}]+\}\}$/; // handles multiple placeholder case as well
  var SINGLE_PLACEHOLDER_REGEX = /^\s*\{\{[^}]+\}\}\s*$/;
  var DECIMAL_REGEX = /^(?:\d{1,8})(?:\.\d{1,2})?$/;

  if(!placeholderMappingFieldsTypeMap) {
    placeholderMappingFieldsTypeMap = extractPlaceholdersFieldTypeMap(docGenPlaceholders);
  }

  // Type-specific validators for static text
  var staticTextValidators = {
    date_time: function(value) {
      return !!ItilUtil.getDateInGivenFormat(value, getDateFormat('filter_format'));
    },
    lookup: function(value) {
      return false; // Static text is invalid for lookup
    },
    number: function(value) {
      return ItilUtil.isIntegerValue(value);
    },
    decimal: function(value) {
      return DECIMAL_REGEX.test(value);
    }
  };

  // Helper function to validate field value based on type
  function validateFieldValue(field, value) {
    var fieldType = field.type;
    if(!value) {
      return { isValid: true, fieldValue: value };
    }

    if(STATIC_TEXT_REGEX.test(value)) {
      var validator = staticTextValidators[fieldType];
      return {
        isValid: validator(value),
        fieldValue: value
      };
    }

    if(STATIC_TEXT_AROUND_PLACEHOLDERS_REGEX.test(value)) {
      return { isValid: false, fieldValue: value };
    }

    if(SINGLE_PLACEHOLDER_REGEX.test(value)) {
      var placeholderKey = value.trim();
      
      // Lookup field handling: For lookup fields, check if the data source of the placeholder is changed
      if(fieldType === 'lookup') {
        var placeholderData = placeholderMappingFieldsTypeMap[placeholderKey];
        if(placeholderData && placeholderData.field_type === 'lookup') {
          var isDataSourceNotChanged = placeholderData.data_source === field.field_options.data_source;
          return {
            isValid: isDataSourceNotChanged,
            fieldValue: value,
            isDataSourceChanged: !isDataSourceNotChanged
          };
        }
        return { isValid: false, fieldValue: value };
      }
      // Other fields handling number, decimal and date
      placeholderKey = (fieldType === 'number' || fieldType === 'decimal') 
        ? extractPlaceholderWithoutLiquidFilter(placeholderKey) 
        : placeholderKey;
      var placeholderMap = placeholderMappingFieldsTypeMap[placeholderKey];
      
      return {
        isValid: !!(placeholderMap && placeholderMap.field_type === fieldType),
        fieldValue: value
      };
    }
    return { isValid: false, fieldValue: value };
  }

  fields.forEach(function(field) {
    var mappedField = fieldMapping[field.name];

    if(!mappedField) {
      fieldErrorMap[field.name] = { isValid: true }; // Newly added field is valid
      return;
    }
    
    // If LHS and RHS field types are same, then the field is valid
    var isFieldTypeOrDataSourceNotChanged = field.type === mappedField.type && (field.type !== 'lookup' || field.field_options.data_source === mappedField.data_source);
    if(isFieldTypeOrDataSourceNotChanged) {
      fieldErrorMap[field.name] = { isValid: true };
      return;
    }

    // Paragraph and text field can include value from all other types except dropdown and lookup 
    if(['paragraph', 'text'].includes(field.type)) {
      var isPreviousTypeDropdownOrLookup = ['dropdown', 'lookup'].includes(mappedField.type);
      fieldErrorMap[field.name] = { fieldValue: mappedField.value, isValid: !isPreviousTypeDropdownOrLookup };
      return;
    }

    // Checkbox and dropdown field cannot be mapped from any other field
    if(['checkbox', 'dropdown'].includes(field.type)) {
      fieldErrorMap[field.name] = {
        isValid: false,
        fieldValue: mappedField.value
      };
      return;
    }

    // Handle rest of the types with field value type validation logic
    if(['date_time', 'lookup', 'number', 'decimal'].includes(field.type)) {
      fieldErrorMap[field.name] = validateFieldValue(field, mappedField.value);
    }
  });

  return fieldErrorMap;
}

function setLocationLookupFieldPlaceholderValue(fields, fieldValidationMap, fieldsValue, containerId) {
  fields.forEach(function(field, index) {
    if (
      field.type !== 'lookup' ||
      field.field_options.data_source != LOCATION_DATA_SOURCE ||
      (fieldValidationMap && fieldValidationMap[field.name] && !fieldValidationMap[field.name].isValid)
    ) {
      return;
    }

    var fieldValue = fieldsValue[field.name];
    // If id exists, no text override needed, it will be handled by formserv_field_customizer.js
    if (!fieldValue || !fieldValue.value || fieldValue.id) return;
    // Wait for dropdown to be converted to select2 dropdown
    setTimeout(function() {
      var $lookupField = jQuery(containerId).find('#field-mapping-' + index + ' .ph-field.lookup .select2-chosen');
      if ($lookupField.length) {
        $lookupField.text(fieldValue.value);
      }
    }, 1000);
  });
}

/* 
  This function extracts the placeholder from the liquid filter expression and returns the placeholder string
  Example: {{ticket.id | abs}} -> {{ticket.id}}
*/
function extractPlaceholderWithoutLiquidFilter(ph) {
  // Extract content inside {{ }}
  var inner = ph
    .slice(ph.indexOf('{{') + 2, ph.indexOf('}}'))
    .trim();

  // Split by pipe and take first part
  var parts = inner.split('|');
  var path = parts[0].trim();

  return '{{'+path+'}}';
}

jQuery(document).ready(function ($) {
  var _documentGenerator = HBSUtils.getTemplates('document_generator/'),
      fieldMapping = _documentGenerator['field_mapping'],
      fieldMappingModal = _documentGenerator['field_map_modal'],
      iframeContainer = '',
      docPlaceholderDialog = $('#doc-gen-place-dialog'),
      triggerDocGenMapping = $('#trigger-doc-gen-mapping'),
      triggerSaveSrFieldsModal = $('#trigger-save-sr-fields-modal'),
      catalogItemForm = $('form#catalogItem'),
      body = $('body');

  var showPrivatePlaceholderUsageWarning = false;
  var openEditMappingModal = false;

  $(document).off(".doc_events");

  // when private placeholder is clicked set the flag to true to show warning message
  $(document).on('click.doc_events', '#doc-gen-place-dialog .private-group+.ph-list .ph-item', function() {
    showPrivatePlaceholderUsageWarning = true;
  });

  // On cancel hide the warning message
  $(document).on('click.doc_events', '#pp-cancel-save', function() {
    $('#private-placeholder-warning').hide();
  });

  $(document).on('click.doc_events', '#pp-proceed-to-save', function() {
    // Save hidden doc gen placeholder mapping modal
    showPrivatePlaceholderUsageWarning = false;
    // close the warning
    $('#private-placeholder-warning').hide();
    // proceed to submit click
    $('#doc-gen-mapping-submit').click();
  });

  /*
    While hiding the modal, reset the flag because if private placeholder was used previously and if it was not saved,
    then the flag was still be true and upon clicking save it will show the warning message
    even if we did not use private placeholder in the current mapping 
  */
  jQuery(document).on('hidden.bs.modal.doc_events', '#doc-gen-mapping', function() {
    $('#private-placeholder-warning').hide();
    showPrivatePlaceholderUsageWarning = false;
  });

  // click event to render mapping data in the catalog item page.
  $(document).on('click.doc_events', '#doc-gen-mapping-submit', function(ev) {
    if(showPrivatePlaceholderUsageWarning) {
      // Show warning message if private placeholders are used
      $('#private-placeholder-warning').show();
      return;
    }
    if(docListViewEnabled) {
      var mapInputs = $('#doc-gen-mapping-content').find('div.field-mapping');
      var mapConstInputs = {};
      var signatureList = [];

      // Validate number and decimal field placeholders
      var isValid = validatePlaceholderValue();
      if(!isValid) return;

      $.each(mapInputs, function(i, elem) {
        var fieldData = jQuery(elem).find('.ph-field').data('field');
        var fieldValue;
        if (elem.hasAttribute('data-signee-name')) {
          var signeeLabel = elem.getAttribute('data-signee-name');
          var fieldName = $(elem).find("input[name='placeholder-name']").val();
          fieldValue = jQuery(elem).find('#inp-endpoint').val();
          var signeeInfo = signatureList.find(function(sign) {
            return sign.label === signeeLabel;
          });
          if (!signeeInfo) {
            signatureList.push({
              label: signeeLabel,
              [fieldName]: fieldValue
            })
          } else {
            signeeInfo[fieldName] = fieldValue;
          }
        } else {
          var fieldValueObj = getFieldValue(fieldData, elem);
          fieldValue = fieldValueObj.value;
          mapConstInputs[fieldData.name] = fieldValueObj;
        }
        validatePlaceholders(fieldValue, elem);
      });
      if(jQuery('.private-field-error').length) return;
      window.initiallySelectedDocFieldValidationMap = null;
      $('#doc_template').val(ItilUtil.jsonStringifyWrapper(mapConstInputs));
      $('#signature_list').val(ItilUtil.jsonStringifyWrapper(signatureList));
      $('select.doc-template-list') && $('select.doc-template-list').valid();
      docViewMapper(mapConstInputs, signatureList, currentlySavedDocTemplate);
      autoDocGenField(mapConstInputs, signatureList, currentlySavedDocTemplate);
    } else {
      var mapInputs = $('#doc-gen-mapping-content').find('div.field-mapping');
      mapConstInputs = {};
      var signatureList = [];
      $.each(mapInputs, function(i, elem) {
        var fieldValue = jQuery(elem).find('#inp-endpoint').val();
        var isFieldMandatory = jQuery(elem).find('.mandatory-field > input').is(':checked');
        validatePlaceholders(fieldValue, elem);
        // If the field mapping is that of a signature
        if (elem.hasAttribute('data-signee-name')) {
          var signeeLabel = elem.getAttribute('data-signee-name');
          var fieldName = $(elem).find("input[name='placeholder-name']").val();
          var signeeInfo = signatureList.find(function(sign) {
            return sign.label === signeeLabel;
          });
          if (!signeeInfo) {
            signatureList.push({
              label: signeeLabel,
              [fieldName]: fieldValue
            })
          } else {
            signeeInfo[fieldName] = fieldValue;
          }
        } else {
          mapConstInputs[$(elem).find("input[name='placeholder-name']").val()] = [fieldValue, isFieldMandatory];
        }
      });
      if(jQuery('.private-field-error').length) return;
      $('#doc_template').val(ItilUtil.jsonStringifyWrapper(mapConstInputs));
      $('#signature_list').val(ItilUtil.jsonStringifyWrapper(signatureList));
      $('select.doc-template-list') && $('select.doc-template-list').valid();
      docViewMapper(mapConstInputs, signatureList);
      autoDocGenField(mapConstInputs, signatureList);
    }
   
    if (page_action == 'edit') {
      formUpdated = true;
    }
    $('#doc-gen-mapping').modal('hide');
    // Need to do make it empty so that "New" tag won't be shown again for the newly mapped placeholder/Signature after submit
    initialDocTempNewlyAddedPlaceholders = {};
    initialDocTempNewlyAddedSignatures = {};
  });

  // for editing field mapping
  $(document).on('click.doc_events', '#edit-field-mapping', function(e){
    e.stopPropagation();
    if(isFormFieldModified()) {
      handleSRUnsavedField();
      openEditMappingModal = true;
    } else {
      triggerDocGenMapping.addClass('edit-field-mapping').click();
    }
  });
  
  // Validate number and decimal field placeholders and static values
  function validatePlaceholderValue() {
    var isValid = true;
  
    var SINGLE_PLACEHOLDER_REGEX = /^\s*\{\{[^}]+\}\}\s*$/;
    var MULTIPLE_PLACEHOLDERS_REGEX = /\{\{[^}]+\}\}/g;
  
    var $form = $('#field-mapping-form');
    var $inputs = $form.find('input.number_range, input.decimal, .ph-field.text input.text');
  
    if (!placeholderMappingFieldsTypeMap) {
      placeholderMappingFieldsTypeMap = extractPlaceholdersFieldTypeMap(docGenPlaceholders);
    }
  
    $inputs.each(function () {
      var $field = $(this);
      var value = $field.val();
      var $phInputWrapper = $field.closest('.ph-input-wrapper');
      var fieldData = $field.closest('.ph-field').data('field');
      var $errorEl = $phInputWrapper.find('.doc-field-placeholder-error');
  
      // Reset errors
      $field.removeClass('error');
      $phInputWrapper.removeClass('validation-error');
      $errorEl.addClass('hide');

      if(['number', 'decimal'].includes(fieldData.type)) {
        /* ---------- Single placeholder validation ---------- */
        if (SINGLE_PLACEHOLDER_REGEX.test(value)) {
          var placeholderKey = value.trim();
          var placeholderWithoutLiquidFilter = extractPlaceholderWithoutLiquidFilter(placeholderKey);
          var placeholderMap = placeholderMappingFieldsTypeMap[placeholderWithoutLiquidFilter];
    
          if (!placeholderMap || placeholderMap.field_type !== fieldData.type) {
            isValid = false;
            $field.addClass('error');
            $phInputWrapper.addClass('validation-error');
            $errorEl
              .text(I18n.t('js_translations.document_template.ph_value_type_mismatch'))
              .removeClass('hide');
          }
          return; // move to next input
        }
    
        /* ---------- Multiple placeholder validation ---------- */
        var matches = value.match(MULTIPLE_PLACEHOLDERS_REGEX);
        if (matches && matches.length > 1) {
          var strippedValue = value
            .replace(MULTIPLE_PLACEHOLDERS_REGEX, '')
            .replace(/\s/g, '');
    
          if (!strippedValue) {
            isValid = false;
            $field.addClass('error');
            $phInputWrapper.addClass('validation-error');
            $errorEl
              .text(I18n.t('js_translations.document_template.multiple_placeholders_error'))
              .removeClass('hide');
            return;
          }
        }
      }
  
      /* ---------- Plain value validation ---------- */
      if (!$field.valid()) {
        isValid = false;
        $phInputWrapper.addClass('validation-error');
      }
    });
  
    /* ---------- Scroll to first error ---------- */
    if (!isValid) {
      var $firstError = $form.find('.validation-error').first();
      if ($firstError.length) {
        $firstError[0].scrollIntoView({
          behavior: 'smooth',
          block: 'center'
        });
      }
    }
  
    return isValid;
  }

  function getSelect2DisplayText(selectedValueText) {
    return selectedValueText.trim() == '...' ? '' : selectedValueText;
  }

  function getFieldValue(field, elem) {
    var fieldValue = { type: field.type };
    var targetElm;
    switch(field.type) {
      case 'date_time': {
        targetElm = jQuery(elem).find('.insert-placeholder-target');
        fieldValue.value = targetElm.val() || '';
        var relativeDayData = targetElm.data('relative-day');
        if(relativeDayData) {
          fieldValue.meta = relativeDayData;
        }
        break;
      }
      case 'dropdown': {
        var $dropdownElem = jQuery(elem).find('.control-element select');
        var selectedOptionData = $dropdownElem.select2('data');
        fieldValue.value = selectedOptionData ? getSelect2DisplayText(selectedOptionData.text) : '';
        fieldValue.id = selectedOptionData && selectedOptionData.element && selectedOptionData.element[0] ? selectedOptionData.element[0].id : '';
        break;
      }
      case 'lookup': {
        var isLocationField = field.field_options.data_source == 1;
        var $lookupElem = isLocationField 
          ? jQuery(elem).find('.control-element select') 
          : jQuery(elem).find('.control-element input.autocomplete_dropdown');
        var selectedOptionData = $lookupElem.select2('data');
        var selectedValueText = jQuery(elem).find('.placeholder-field-container.dropdown').find('.select2-chosen').text();
        fieldValue.value = getSelect2DisplayText(selectedValueText);
        fieldValue.id = (selectedOptionData && selectedOptionData.id && selectedOptionData.id !== '-1') ? selectedOptionData.id : '';
        fieldValue.data_source = field.field_options.data_source;
        break;
      }
      case 'checkbox': {
        fieldValue.value = jQuery(elem).find('input').is(':checked');
        break;
      }
      default: {
        fieldValue.value = jQuery(elem).find('.insert-placeholder-target').val() || '';
        break;
      }
    }
    return fieldValue;
  }

  /*
    Check if private field placeholders are used in any field and show error,
    if the user does not have the privilege to manage restricted field group placeholders
    Check if html placeholders are used in any field and show error, since they can cause layout issue while generating document
  */
  function validatePlaceholders(fieldValue, elem) {
    if(typeof fieldValue !== 'string') return; // Skip checkbox field value validation, since it was a boolean value
    var isPrivatePlaceholderUsed = false;
    var isHtmlPlaceholderUsed = false;
    var tokenizedExpressions = ItilUtil.tokenizeLiquidExpressions(fieldValue);
    var privateFieldPlaceholders = [];
    var htmlPlaceholders = [];
    var $phInputWrapper = $(elem).find('.ph-input-wrapper');
    if(tokenizedExpressions.length) {
      tokenizedExpressions.forEach(function(tokenizedExpression) {
        if (userFieldsData.htmlPlaceholders && userFieldsData.htmlPlaceholders.includes(tokenizedExpression)) { // Check if any html placeholder was used in the field
          isHtmlPlaceholderUsed = true;
          htmlPlaceholders.push(tokenizedExpression);
        } else if (userFieldsData.notOldSandbox && !userFieldsData.hasManageRestrictedFieldGroupPlaceholdersPrivilege && userFieldsData.privateFieldPlaceholders && userFieldsData.privateFieldPlaceholders.includes(tokenizedExpression)) { // Check if any private placeholder was used in the field
          isPrivatePlaceholderUsed = true;
          privateFieldPlaceholders.push(tokenizedExpression);
        }
      });
    }

    // Show error message if private placeholder or html placeholder was used
    $phInputWrapper.find('.private-field-error-msg').remove();
    if(isPrivatePlaceholderUsed || isHtmlPlaceholderUsed) {
      var errorMessage = '';
      if (isHtmlPlaceholderUsed) {
        errorMessage = I18n.t('js_translations.document_template.restricted_placeholder_error_info', {field_placeholders: htmlPlaceholders.join(', ')});
      }
      if (isPrivatePlaceholderUsed) {
        errorMessage = errorMessage + ' ' + I18n.t('js_translations.document_template.private_placeholder_error_info', {field_placeholders: privateFieldPlaceholders.join(', ')});
      }
      $phInputWrapper
      .addClass('private-field-error')
      .append(
        '<p class="private-field-error-msg">'+errorMessage+'</p>'
      );
    } else {
      $phInputWrapper.removeClass('private-field-error');
    }
  }
  
  // partial to render the mapping in catalog item page.
  function docViewMapper(mapInupts, signatureMapping, documentTemplateInfo) {
    var mappedInfo = JSON.parse(ItilUtil.jsonStringifyWrapper(mapInupts));
    var signatureList = [];
    signatureList = signatureMapping.map(function(signature) {
      return {
        label: signature.label,
        signeeInfo: {
          signeeName: { labelKey: 'js_translations.document_template.signee_name', value: signature.signeeName },
          signeeEmail: { labelKey: 'js_translations.document_template.signee_email', value: signature.signeeEmail }
        }
      }
    });

    $('#doc-view-mapper').html(fieldMapping({
      document_name: $('.doc-template-list').find('.select2-choice').text().trim()+'.pdf',
      mapInupts: mappedInfo,
      signatureList: signatureList,
      docGenViaWorkflowEnabled: docGenViaWorkflowEnabled,
      docListViewEnabled: docListViewEnabled,
      placeholders: docListViewEnabled ? documentTemplateInfo.form.fields : []
    }));

    if(docListViewEnabled) {
      var fieldsValueMap = getFieldNameValueMapping(mapInupts);
      renderPlaceholderFields(documentTemplateInfo, '#doc-view-mapper', false, fieldsValueMap, mapInupts);
      setLocationLookupFieldPlaceholderValue(documentTemplateInfo.form.fields, null, mapInupts, '#doc-view-mapper');
      jQuery('#doc-view-mapper').find('input, textarea, select').addClass('disabled');
    }

    $('#doc-view-mapper').show();
  }

  function isFormFieldModified() {
    var srFormData = window.srFormData;
    var fields = srFormData.srFormInstance.getCustomFieldJson();
    // Check if item has fields
    if(!fields.length) return false;
    var isFieldModified = false;
    var savedFieldIdNameMapping = getFieldIdNameMapping(srFormData.catalogCustomFields);

    var isDependentFieldModified = function(subCategoryField) {
      if(!subCategoryField) return false;
      var isSubCategoryFieldModified = savedFieldIdNameMapping[subCategoryField.id] && (savedFieldIdNameMapping[subCategoryField.id] !== subCategoryField.label);
      var itemField = subCategoryField.fields && subCategoryField.fields[0];
      var isItemFieldModified = itemField && savedFieldIdNameMapping[itemField.id] && (savedFieldIdNameMapping[itemField.id] !== itemField.label);
      return isSubCategoryFieldModified || isItemFieldModified;
    }

    var isNormalFieldModified = function(field, isSection) {
      var fieldOptions = field.field_options;
      var isFieldCreatedOrDeleted = false;
      if(isSection) {
        isFieldCreatedOrDeleted = (!sectionField.parent_id && sectionField.action === 'edit') || sectionField.action === 'delete';
      } else {
        isFieldCreatedOrDeleted = ['create', 'delete'].includes(field.action);
      }
      return isFieldCreatedOrDeleted || 
        savedFieldIdNameMapping[field.id] && (savedFieldIdNameMapping[field.id] !== field.label) || 
        fieldOptions && fieldOptions.dependent && isDependentFieldModified(field.fields[0]);
    }

    for(field of fields) {
      // Check if any field added/deleted/name updated
      if(isNormalFieldModified(field)) {
        isFieldModified = true;
        break;
      }
      // Check if any field added/deleted/name updated under dynamic section
      if(field.field_options && field.field_options.isSection && field.fields && field.fields.length) {
        for(sectionField of field.fields) {
          if(isNormalFieldModified(sectionField, true)) {
            isFieldModified = true;
            break;
          }
        }
        // Break out of main for loop
        if(isFieldModified) break;
      }
    }
    return isFieldModified;
  }

  function getFieldIdNameMapping(srFields, fieldIdNameMap) {
    var fieldIdNameMap = fieldIdNameMap || {};
    srFields.forEach(function(field) {
      if(field.id) {
        fieldIdNameMap[field.id] = field.label;
      }
      if(field.fields && field.fields.length) {
        getFieldIdNameMapping(field.fields, fieldIdNameMap);
      }
    });
    return fieldIdNameMap;
  }

  /* 
    If any field added/deleted/name updated, show a warning modal to save the item as draft to save the fields 
    before proceeding with placeholder mapping.
  */
  function handleSRUnsavedField(isNewDocLink) {
    triggerSaveSrFieldsModal.click();
    // Show shimmer only during new template mapping case
    if(isNewDocLink) {
      // Using the below class hiding doc gen mapping modal in hidden state
      body.addClass('hide-doc-gen-placeholder-map');
      $('#save-sr-form-confirm-modal').addClass('show-shimmer');
    }
  }

  // On cancelling save as draft popup, continue with opening doc gen placeholder mapping side modal.
  $(document).on('click.doc_events', '#save-sr-form-confirm-modal-cancel', function() {
    if(openEditMappingModal) {
      // Open doc gen mapping modal
      openEditMappingModal = false;
      triggerDocGenMapping.addClass('edit-field-mapping').click();
    } else {
      // Show the hidden doc gen mapping modal
      body.removeClass('hide-doc-gen-placeholder-map');
    }
  });

  // On clicking save as draft button in the popup, save the item in draft state
  $(document).on('click.doc_events', '#save-sr-form-confirm-modal-submit', function() {
    $(this).addClass('disabled');
    // In backend, using intermediate_save property we redirect to edit page instead of list page, since user has to continue to edit
    catalogItemForm.append('<input name="intermediate_save" type="hidden" value="true">');
    // If the save is done while user tried to edit doc gen field mapping, skip saving doc gen mapping since no changes were made.
    if(!openEditMappingModal) {
      $('#doc-gen-mapping-submit').click();
    }
    $('#save_as_draft').click();
  });

  // placeholder events
  $('#doc-gen-placeholder-close').on('click.doc_events', function(ev) {
    ev.preventDefault();
    $('.ph-input-wrapper .l_placeholder.active').removeClass('active');
    docPlaceholderDialog.hide();
  });

  // before inserting the placeholder, focus the target field
  $(document).on('beforePlaceholderInsert.doc_events', function(e, activeTargetField){
    if(activeTargetField.data('replace-value') == 'true') {
      activeTargetField.val('');
    }
  });

  // after inserting the placeholder, hide the dialog
  $(document).on('afterPlaceholderInsert.doc_events', function(e, activeTargetField){ 
    if(activeTargetField.data('remove-focus') == 'true') {
      activeTargetField.blur();
    }
    $('.ph-input-wrapper .l_placeholder.active').removeClass('active');
    docPlaceholderDialog.hide();
    // Clear previous relative day data, if the field is a date_time field
    var $phInputWrapper = activeTargetField.closest('.ph-input-wrapper');
    var fieldData = $phInputWrapper.find('.ph-field').data('field');
    if(fieldData && fieldData.type === 'date_time') {
      activeTargetField.data('relative-day', null); // Clear relative day data
      $phInputWrapper.find('.relative-day-info-container').html('').addClass('hide');
    }
  });

  // on clicking the placeholder icon set current target's input active and placeholder dialog logic.
  var currentTargetField, placeholderFieldData, currentTargetFieldPlaceholderType, currentTargetFieldDataSource;
  $(document).on('click.doc_events', '.ph-input-wrapper .l_placeholder', function(ev) {
    ev.preventDefault();
    $('.l_placeholder.active').removeClass('active');
    if(docListViewEnabled) {
      // Field focus logic
      placeholderFieldData = $(this).data();
      currentTargetFieldPlaceholderType = placeholderFieldData.placeholderType;
      currentTargetFieldDataSource = placeholderFieldData.dataSource;
      var placeholderType = currentTargetFieldPlaceholderType;
      var isLookupField = placeholderType === 'lookup';
      var focusableFieldType = ['date_time', 'lookup'].includes(placeholderType) ? 'text' : placeholderType;
      var $documentPhContainer = $('#document-ph-container');

      // Focus the respective field
      if(focusableFieldType) {
        currentTargetField = placeholderFieldData.signeeField ? $(this).prev() : $(this).prev().find('.placeholder-field-container.' + focusableFieldType).find('input, textarea');
        currentTargetField.focus();
        // Focus the lookup drodown using select2
        if(isLookupField) {
          currentTargetField.closest('.ph-field').find('.placeholder-field-container.dropdown .select2-focusser').focus();
        }
      }

      var showHideRelativeDayTriggerAndHoverTriggerButtons = function($phField, show) {
          var $tiggerBtn = $phField.find('.relative-day-tigger-btn');
          var $hoverTiggerBtn = $phField.find('.relative-day-hover-tigger-btn');
          if(show) {
            $tiggerBtn.show().prev().removeClass('show-as-btn');
            $hoverTiggerBtn.show();
          } else {
            $tiggerBtn.hide().prev().addClass('show-as-btn');
            $hoverTiggerBtn.hide();
          }
      }

      // Filter the placeholders based on the field type and data source
      // For 'text' or 'paragraph' fields, show all placeholders except lookup type, since we already has that field in text type as well.
      if(['text', 'paragraph'].includes(currentTargetFieldPlaceholderType)) {
        $documentPhContainer.find('li.ph-item').each(function() {
          var fieldType = $(this).data('field-type');
          if(fieldType === 'date_time') {
            // hide relative day trigger and hover trigger buttons for text and paragraph fields
            showHideRelativeDayTriggerAndHoverTriggerButtons($(this), false);
          }
          $(this).toggle(fieldType !== 'lookup');
        });
        $documentPhContainer.find('.user-fg-name').show();
        $documentPhContainer.find('.nav-tabs > li').show();
      } else {
        // Field filtering logic
        $documentPhContainer.find('.tab-content .tab-pane').each(function() {
          // Show only the placeholders with the same field type and data source
          $(this).find('li.ph-item').each(function() {
            var fieldType = $(this).data('field-type');
            var shouldShow = fieldType === currentTargetFieldPlaceholderType;
            // For lookup fields, also check if data_source matches
            if(fieldType === 'lookup' && currentTargetFieldPlaceholderType === 'lookup') {
              var placeholderDataSource = $(this).data('data-source');
              var targetDataSource = currentTargetFieldDataSource;
              if(currentTargetFieldDataSource === ALL_USERS_DATA_SOURCE && ALL_USERS_SUPPORTED_DATA_SOURCES.includes(placeholderDataSource)) {
                shouldShow = true;
              } else {
                shouldShow = placeholderDataSource === targetDataSource;
              }
            } else if(currentTargetFieldPlaceholderType === 'date_time' && shouldShow) {
              showHideRelativeDayTriggerAndHoverTriggerButtons($(this), true);
            }
            $(this).toggle(shouldShow);
          });

          // Hide the User field group section, if any of the placeholders is not visible inside it
          $(this).find('.user-fg-name').each(function() {
            // Check if sibling .ph-list .ph-item buttons are display none or not
            var visibleItems = $(this).next('.ph-list').find('li.ph-item').filter(function() {
              return $(this).css('display') !== 'none';
            }).length;
            $(this).toggle(visibleItems > 0);
          });

          // Hide the placeholders tab in right sidebar if the placeholder list is empty
          var visibleItems = $(this).find('li.ph-item').filter(function() { return $(this).css('display') !== 'none'; }).length;
          $(this).closest('#document-ph-container').find('.nav-tabs a[href=#'+$(this).attr('id')+']').parent().toggle(visibleItems > 0);

        });
      }
      // Make the first tab visible in the right sidebar of placeholder popup
      var firstVisibleTab = null;
      $documentPhContainer.find('.nav-tabs li').each(function() {
        if ($(this).css('display') !== 'none') {
          firstVisibleTab = $(this);
          return false; // Break the loop
        }
      });
      if (firstVisibleTab && firstVisibleTab.length > 0) {
        firstVisibleTab.find('a').trigger('click');
      }
    } else {
      $(this).prev().focus();
    }
    $(this).addClass('active');

    var elementOffset =  $(this).offset();
    var elementLeftOffset = elementOffset && elementOffset.left;
    var rtl = $("html").attr("dir") === "rtl";
    docPlaceholderDialog.css(rtl ? {'right': (jQuery(window).width() - elementLeftOffset + 4) + 'px'} : {'left': elementLeftOffset + 40 + 'px'});
    var docPlaceholderDialogHeight = docPlaceholderDialog.height() + 40; // with padding

    var elementTopOffset = elementOffset.top - $(window).scrollTop(); // top of the {+} in the viewport
    var viewportHeight = window.innerHeight;
    var top = '10px';
    var bottom = 'auto';
    if (viewportHeight - elementTopOffset > docPlaceholderDialogHeight) { 
      // if the dialog fits in the viewport near the {+}, show the dialog 40px above the {+}
      top = elementTopOffset - 40 + 'px';
    } else if (viewportHeight < docPlaceholderDialogHeight) {
      // if the viewport is smaller than the dialog, show the dialog 10px from the top of the viewport
      top = '10px';
    } else { 
      // else, show the dialog 40px above the bottom of the viewport
      top = 'auto'; bottom = '40px';
    }
    docPlaceholderDialog.css('top', top);
    docPlaceholderDialog.css('bottom', bottom);
    
    docPlaceholderDialog.show();
  });

  // doc gen modal event - on show load iframe and extract placeholders/render edit mode.
  $(document).on('shown.bs.modal', '#doc-gen-mapping', function(e){
    var attachId = $('#catalog_item_template_id option:selected').attr('data-attach-id'),
    docTemplateId = $('#catalog_item_template_id option:selected').val(),
    docTemp = currentlySavedDocTemplate;
    docTempFields = docTemp.form && docTemp.form.fields;
    iframeUrl = window.location.origin+'/ws/'+window.currentWorkspace.id+'/a/admin/document-templates/'+docTemplateId+'/preview';
    iframeContainer = "<iframe id='docPreview' src="+iframeUrl+" frameborder='0'></iframe>";
    
    $('.doc-viewer #loader').show();
    if(!placeholderMappingFieldsTypeMap) {
      placeholderMappingFieldsTypeMap = extractPlaceholdersFieldTypeMap(docGenPlaceholders);
    }
    // Get field types for which the placeholders are present, to show the placeholder mapping icon for the respective fields
    var uniqueFieldTypes = Array.from(new Set(Object.values(placeholderMappingFieldsTypeMap).map(ph => ph.field_type)));
    var phBtnSupportedFields = uniqueFieldTypes.filter(fieldType => placeholderButtonSupportedFields.includes(fieldType));
    // If a configuration is saved and we click on the edit button we display the saved value and signs
    if (triggerDocGenMapping.hasClass('edit-field-mapping')) {
      var fieldMapping = JSON.parse($('#doc_template').val());
      var signatureList = JSON.parse($('#signature_list').val()) || [];
      signatureList = signatureList.map(function(signature) {
        return {
          label: signature.label,
          signeeInfo: {
            signeeName: { labelKey: 'js_translations.document_template.signee_name', value: signature.signeeName },
            signeeEmail: { labelKey: 'js_translations.document_template.signee_email', value: signature.signeeEmail }
          }
        }
      });

      loadIframe();

      $('#map-fields-modal').html(fieldMappingModal({
        placeholders: docListViewEnabled ? docTempFields : fieldMapping,
        placeholderValues: fieldMapping,
        signatureList: signatureList,
        pageType: 'edit',
        docGenViaWorkflowEnabled: docGenViaWorkflowEnabled,
        newlyAddedPlaceholders: initialDocTempNewlyAddedPlaceholders,
        newlyAddedSignatures: initialDocTempNewlyAddedSignatures,
        docListViewEnabled: docListViewEnabled,
        placeholderButtonSupportedFields: phBtnSupportedFields,
        dataTypesI18nMap: dataTypesI18nMap
      }));

      if(docListViewEnabled) {
        // use window.initiallySelectedDocFieldValidationMap if it exist, it was the actual saved mapping field validation map
        var fieldValidationMap = window.initiallySelectedDocFieldValidationMap || getFieldValidationMap(docTempFields, fieldMapping);
        var fieldsValueMap = getFieldNameValueMapping(fieldMapping);
        // set empty value for field, it its value doesn't match the field type
        alterFieldValueBasedOnValidation(fieldsValueMap, fieldValidationMap, docTempFields);
        renderAndModifyPlaceholderFields(docTemp, fieldsValueMap, fieldMapping);
        setLocationLookupFieldPlaceholderValue(docTempFields, fieldValidationMap, fieldMapping, '#map-fields-modal');
        showDataTypeChangeError(fieldValidationMap, '#map-fields-modal');
      }

      // Show warning banner and disable placeholder input and save button if private placeholders are used and user does not have the privilege
      if(userFieldsData.notOldSandbox && !userFieldsData.hasManageRestrictedFieldGroupPlaceholdersPrivilege) {
        var hasPrivateFieldPlaceholderUsed = isPrivateFieldPlaceholderUsed(fieldMapping) || isPrivateFieldPlaceholderUsed(signatureList, true);
        if(hasPrivateFieldPlaceholderUsed) {
          $('#doc-gen-mapping').addClass('private-placeholder-used');
          $('#private-placeholder-used-warning-banner')
            .removeClass('hide')
            .fsBanner({
              content: I18n.t('js_translations.document_template.private_placeholder_usage_warning'),
              canClose: false,
              type: 'warning'
            });
          $('#doc-gen-mapping-submit').addClass('disabled');
        }
      }
    } else {
      privateApiAjax({
        url: API_V2_PATH + "/ws/"+window.currentWorkspace.id+"/admin/document_templates/"+ docTemplateId,
        type: 'GET',
        success: function(response) {
          var documentTemplateInfo = response.document_template || {};
          currentlySavedDocTemplate = documentTemplateInfo;
          var placeholderInfo = (docListViewEnabled ? documentTemplateInfo.form.fields : documentTemplateInfo.placeholders) || [] ;
          var signatureInfo = documentTemplateInfo.signature_info || [];
          
          if (signatureInfo.length > 0) {
            var signatureList = [];
            signatureList = generateSignatureConfiguration(attachId, signatureInfo);
          } else {
            // Show the document within the pdf-viewer
            loadIframe();
          }
          
          $('#map-fields-modal').html(fieldMappingModal({
            placeholders: placeholderInfo,
            signatureList: signatureList,
            pageType: 'new',
            docGenViaWorkflowEnabled: docGenViaWorkflowEnabled,
            docListViewEnabled: docListViewEnabled,
            placeholderButtonSupportedFields: phBtnSupportedFields,
            dataTypesI18nMap: dataTypesI18nMap
          }));

          if(docListViewEnabled) {
            renderAndModifyPlaceholderFields(documentTemplateInfo, '', {});
          }

          // After placeholders are loaded remove shimmer from the intermediate warning popup
          $('#save-sr-form-confirm-modal').removeClass('show-shimmer');
        },
        error: function(){
          $('.doc-viewer #loader').hide();
          toastr.error(I18n.t("js_translations.common.something_went_wrong"));
        }
      });
    }
  });

  function renderAndModifyPlaceholderFields(documentTemplateInfo, fieldValuesMap, mapInupts) {
    renderPlaceholderFields(documentTemplateInfo, '#map-fields-modal', true, fieldValuesMap, mapInupts);
    var $mapFieldsModal = $('#map-fields-modal');
    $mapFieldsModal
      .find('.placeholder-field-container.text, .placeholder-field-container.number, .placeholder-field-container.decimal, .ph-field.lookup .placeholder-field-container.text')
      .find('input')
      .addClass('insert-placeholder-target')
    $mapFieldsModal
      .find('.placeholder-field-container.paragraph')
      .find('textarea')
      .addClass('insert-placeholder-target');
    $mapFieldsModal
      .find('.ph-field.date_time, .ph-field.number, .ph-field.decimal, .ph-field.lookup .placeholder-field-container.text')
      .find('input')
      .data({
        'replace-value': 'true',
        'remove-focus': 'true'
      });
    $mapFieldsModal
      .find('.ph-field.date_time .placeholder-field-container.text')
      .find('input')
      .attr('tabindex', '-1');
    
    // add validation for number field via class rule 'number_range'
    $mapFieldsModal.find('.placeholder-field-container.number')
      .find('input.number')
      .removeClass('number')
      .addClass('number_range');

    $("#field-mapping-form").validate({
      ignore: "*", // we will trigger validation manually
      errorPlacement: function (error, element) {
        error.appendTo(
          element.closest(".ph-input-wrapper")
        );
      }
    });

    // add validation for text field via class rule 'field_maxlength'
    $mapFieldsModal.find('.ph-field.text').each(function() {
      var fieldData = $(this).data('field');
      $(this).find('[name="' + fieldData.name + '"]').rules('add', {
        field_maxlength: TEXT_MAX_LENGTH,
        messages: {
          field_maxlength: I18n.t('js_translations.warning.maxlength_restriction', { maxlength: TEXT_MAX_LENGTH })
        }
      });
    });

  }

  function showDataTypeChangeError(fieldValidationMap, modalContainer) {
    jQuery(modalContainer).find('.ph-field-mapping .ph-input-wrapper').each(function() {
      var $pfFieldContainer = jQuery(this).find('.ph-field')
      var fieldData = $pfFieldContainer.data('field');
      var fieldValidationData = fieldValidationMap[fieldData.name];
      if(!fieldValidationData.isValid) {
        var errorText = fieldValidationData.isDataSourceChanged ? 'js_translations.document_template.ph_data_source_change_error' : 'js_translations.document_template.ph_data_type_change_error';
        jQuery(this).addClass('data-type-error');
        jQuery(this).find('.doc-field-placeholder-error')
        .text(
          I18n.t(errorText, {
            placeholder_name: fieldValidationData.fieldValue && fieldValidationData.fieldValue.length > 35
              ? fieldValidationData.fieldValue.slice(0, 35) + '...'
              : (fieldValidationData.fieldValue || '')
          })
        )
        .removeClass('hide');
      }
    });
  }

  function isPrivateFieldPlaceholderUsed(fieldMapping, isSignatureMapping) {
    var tokenizedExpressions = [];
    if(isSignatureMapping) {
      // Collect all the placeholders under signee name and email
      fieldMapping.forEach(function(signature) {
        var signeeInfo = signature.signeeInfo;
        var signeePlaceholders = signeeInfo.signeeName.value + ' ' + signeeInfo.signeeEmail.value
        tokenizedExpressions = tokenizedExpressions.concat(ItilUtil.tokenizeLiquidExpressions(signeePlaceholders))
      });
    } else {
      // Collect all the direct field placeholders other than from Signee infos
      if(docListViewEnabled) {
        Object.values(fieldMapping).forEach(function(fieldData) {
          if(typeof fieldData.value === 'string') {
            tokenizedExpressions = tokenizedExpressions.concat(ItilUtil.tokenizeLiquidExpressions(fieldData.value));
          }
        });
      } else {
        Object.values(fieldMapping).forEach(function(fieldData) {
          tokenizedExpressions = tokenizedExpressions.concat(ItilUtil.tokenizeLiquidExpressions(fieldData[0]));
        });
      }
    }
    // Check if any private placeholder was present in the collected placeholders
    return userFieldsData.privateFieldPlaceholders.some(function(restrictedField) {
      return tokenizedExpressions.includes(restrictedField);
    });
  }
  
  // This function handles the signature config response and initializes the page
  function generateSignatureConfiguration(attachId, signatureInfo) {
    var signatureList = [];
    signatureInfo.forEach(function(sign, idx) {
      var existingIndex = signatureList.findIndex(function(ele) {
        return ele.label === sign.name;
      });

      if (existingIndex === -1) {
        signatureList.push({
          label: sign.name,
          signeeInfo: {
            signeeName: { labelKey: 'js_translations.document_template.signee_name', value: ''},
            signeeEmail: { labelKey: 'js_translations.document_template.signee_email', value: ''}
          }
        });
      }
    });

    loadIframe();
    return signatureList;
  }

  // when datepicker is changed, update the text field with the date value for the placeholder field
  $(document).on('change.doc_events', 'input.hasDatepicker', function () {
    var parentEl = $(this).closest('.ph-field.date_time');
    var targetInput = parentEl.find('.placeholder-field-container.text').find('input');
    targetInput.val($(this).val()).trigger('blur');
    // Clear the relative day data, if date selected via datepicker
    targetInput.data('relative-day', null);
  });

  // Prevent input in text field for date_time placeholders - restrict data entry
  $(document).on('keydown.doc_events keypress.doc_events', '.ph-field.date_time .placeholder-field-container.text input', function (e) {
    e.preventDefault();
    return false;
  });

  // when lookup hidden text field input value is changed, show the value in actual lookup dropdown
  $(document).on('blur.doc_events', '.ph-field.lookup .placeholder-field-container.text input', function () {
    var parentEl = $(this).closest('.ph-field.lookup');
    var fieldData = parentEl.data('field');
    var selectedValueText = $(this).val();
    var $phInputWrapper = parentEl.closest('.ph-input-wrapper');
    var isLocationField = fieldData.field_options.data_source == 1;
    if(isLocationField) {
      parentEl.find('.placeholder-field-container.dropdown select').select2('val', '');
    } else {
      // Need to set the value to -1, so that lookup field will show cross icon to clear the value.
      parentEl.find('.placeholder-field-container.dropdown input.autocomplete_dropdown').val('-1').trigger('change'); 
    }
    parentEl.find('.placeholder-field-container.dropdown').find('.select2-chosen').text(selectedValueText);
    if(selectedValueText) {
      $phInputWrapper.removeClass('data-type-error').find('.doc-field-placeholder-error').addClass('hide');
      $phInputWrapper.find('.ph-input-btn').addClass('show-edit-btn');
    }
  });

  // Callback called when date_time input, text, number, decimal, paragraph field is blurred
  $(document).on('blur.doc_events', 
    '.ph-field.date_time .placeholder-field-container.text input, .ph-field.text .placeholder-field-container.text input, .placeholder-field-container.number input, .placeholder-field-container.decimal input, .placeholder-field-container.paragraph textarea',
    function () {
      var $phInputWrapper = $(this).closest('.ph-input-wrapper');
      var $phInputBtn = $phInputWrapper.find('.ph-input-btn');
      if($(this).val()) {
        $phInputWrapper.removeClass('data-type-error').find('.doc-field-placeholder-error').addClass('hide');
        $phInputWrapper.find('.date-clear-btn').removeClass('hide');
        $phInputBtn.addClass('show-edit-btn');
      } else {
        $phInputBtn.removeClass('show-edit-btn');
        $phInputWrapper.find('.date-clear-btn').addClass('hide');
      }
    }
  );

  // Callback called when checkbox, dropdown, lookup (location dropdown, all users autocomplete) value is changed
  $(document).on('change.doc_events',
    '.placeholder-field-container.checkbox input, .placeholder-field-container.dropdown select, .placeholder-field-container.lookup select,  .placeholder-field-container.autocomplete_dropdown input.autocomplete_dropdown',
    function () {
      var $phInputWrapper = $(this).closest('.ph-input-wrapper');
      var $phInputBtn = $phInputWrapper.find('.ph-input-btn');
      if($(this).val()) {
        $phInputWrapper.removeClass('data-type-error').find('.doc-field-placeholder-error').addClass('hide');
        $phInputBtn.addClass('show-edit-btn');
      } else {
        $phInputBtn.removeClass('show-edit-btn');
      }
    }
  );

  $(document).on('click.doc_events', '.date-clear-btn', function () {
    var $phInputWrapper = $(this).closest('.ph-input-wrapper');
    var $phInput = $phInputWrapper.find('.placeholder-field-container.text').find('input');
    $phInput.val('').trigger('blur');
    $phInput.data('relative-day', null); // Clear relative day data
    $phInputWrapper.find('.relative-day-info-container').html('').addClass('hide');
  });

  $(document).on("submit", "#field-mapping-form", function (e) {
    e.preventDefault(); // stops form submit request
  });
  
  // if mapping is not configured then we should reset the template_id
  $(document).on('hidden.bs.modal', '#doc-gen-mapping', function () {
    var docMapper = JSON.parse($('#doc_template').val());
    if (Object.keys(docMapper).length === 0){
      $("#catalog_item_template_id").val('').trigger('change');
    }
    $('#iframeContainer').empty().removeClass('hide-preview');
    $('#doc-gen-placeholder-close').trigger('click');
  });


  // on changing document template select loader is added in the modal to fetch document placeholders
  $(document).on('change.doc_events', '#catalog_item_template_id', function(e) {
    var isSRFieldModified = false;
    $('#doc-view-mapper').html('');
    $('#auto-generate-document').addClass('hide');
    $('#doc_template').val('{}');
    $('#signature_list').val('[]');
    triggerDocGenMapping.removeClass('edit-field-mapping');
    $('#map-fields-modal').html("<div class='sloading loading-small loading-block'></div>");
    if (!$(this).val()) return;
    isSRFieldModified = isFormFieldModified();
    if(isSRFieldModified) {
      handleSRUnsavedField(true);
    }
    // when isSRFieldModified is true, doc gen placeholder mapping modal will still be opened in visiblity hidden state
    triggerDocGenMapping.click();
    if(isSRFieldModified) {
      // Hide Doc Gen mapping placeholder modal backdrop, since it was opened in visiblity hidden state
      $('.modal-backdrop:last').addClass('hide-doc-gen-modal-backdrop');
    }
  });

  // on toggling auto generate document, open auto gen doc confirm modal
  $(document).on('click.doc_events', '#auto-generate-document-toggle .toggle-button.active:not(.disabled)', function(e) {
    e.stopPropagation();
    $("#trigger-auto-gen-doc-confirm-modal").click();
  });

  // On cancelling auto gen doc confirm modal, reset the toggle button
  $(document).on('click.doc_events', '#auto-gen-doc-confirm-modal-cancel', function(e) {
    $('#auto-generate-document-toggle .toggle-button').click();
  });

  // Show mapping component on hover when signatureList is present
  function positionMappingComponent($toggle) {
    var $popover = jQuery('#auto-gen-doc-mapping-tooltip-source');
    if (!$popover.length) return;
    var rect = $toggle[0].getBoundingClientRect();
    var gap = 12;
    $popover.addClass('is-visible');
    var popoverWidth = $popover.outerWidth();
    var left = rect.left + (rect.width / 2) - (popoverWidth / 2);
    $popover.css({
      left: Math.max(8, left) + 'px',
      top: (rect.top - gap) + 'px',
      transform: 'translateY(-100%)'
    });
  }
  $(document).on('mouseenter.doc_events', '#auto-generate-document-toggle.show-custom-mapping-tooltip', function() {
    positionMappingComponent(jQuery(this));
  });
  $(document).on('mouseleave.doc_events', '#auto-generate-document-toggle.show-custom-mapping-tooltip', function() {
    jQuery('#auto-gen-doc-mapping-tooltip-source').removeClass('is-visible');
  });
  
  // Listen for relative day data saved event and store it in active placeholder input
  $(document).on('relativeDaySavedData.doc_events', function(e, relativeDayData) {
    /* 
      Using variable active_email_body from this file public/javascripts/placeholder-events.js
      to add relative day data to the target field
    */
    if (active_email_body) {
      active_email_body.data('relative-day', {
        days: relativeDayData.days,
        operator: relativeDayData.operator
      });
      showRelativeDayInfo(active_email_body.closest('.ph-input-wrapper'), relativeDayData);
    }
  });

  function loadIframe() {
    try {
      $('#iframeContainer').html(iframeContainer);
      $('.doc-viewer #loader').show();
      $('#docPreview').on('load', hideLoader);
    } catch (error) {
      hideLoader();
      console.error('Error while rendering document:', error);
    }
  }

  function hideLoader() {
    $('.doc-viewer #loader').hide();
  }


  $('#doc-gen-place-dialog')
    .on('shown.bs.modal', function (e) {
      // Stop event from bubbling up to the parent modal (#doc-gen-mapping)"
      e.stopPropagation();
    }).draggable({
      cancel : '.placeholder-list'
    });

});