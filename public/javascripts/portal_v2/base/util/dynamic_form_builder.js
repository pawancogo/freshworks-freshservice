// General HTML Structure Returned : 
// <main_element_type class= 'parent_div_class'>
// 	<div class="label_parent_class">
// 		<label class="label_class">
// 			Label
// 		</label>
// 	</div>
// 	<div class="element_parent_class">
// 		<div class="element_class">
//			Element
// 		</div >
// 	</div>
// </main_element_type>
//
// Example usage:
// var custom_options = {
//   "main_element_type": "div",
//   "container": "#initiator-form-fields",
//   "replace_container": false,
//   "dropdown_blank": true,
//   "parent_container": "#initiator-form-fields",
//   'applyCharacterLimitForUrl': true,
//   "isTwoColumnLayout": true,
//   "config_id": ctx.params.configId,
//   "module": "journey",
//   "control_elem_name_attr_prefix": 'journey_request',
//   "maxAttachmentLimit": FORM_OPTIONS.max_attachment_size_limit
// }
// DynamicFormBuilder.init_cf(fieldConfig, custom_options, fieldValue);

var DynamicFormBuilder = {
  initialize_fields: function (field, options, val) {
    this.custom_field_options = options;
    this.parent_div_class = field.type + (options.parent_div_class || "");
    this.label_class = options.label_class || "";
    this.label_parent_class = options.label_parent_class || "control-label";
    this.element_class = options.element_class || "";
    this.element_parent_class = options.element_parent_class || "control-element";
    this.child_dropdown_class = options.child_dropdown_class || "child_dropdown";
    this.container = jQuery(options.container) || jQuery("body");
    this.options_wrapper = options.options_wrapper || false;
    this.disabled = options.enabled || false;
    this.ignore_required = options.ignore_required || false; 			// Should Required Check be skipped or not
    this.required = this.ignore_required ? false : field.required;
    this.show_required_star = field.required;
    this.placeholder = field.placeholder ? this.unescapeHtml(field.placeholder) : "";
    this.selected_choice = options.selected_choice || false;			// For populating Nested Fields
    this.parent_field = options.parent_field || ""; 				// For populating Nested Fields
    this.return_element = options.return_element || false; 			// Return the element
    this.level = options.level || 1;
    this.main_element_type = options.main_element_type || "div";
    this.dropdown_blank = options.dropdown_blank || false;
    this.name = (field.custom_name != undefined) ? field.custom_name : field.name;
    this.show_only_options = field.show_only_options || false;
    this.config_id = options.config_id || false;						// form config id
    this.control_elem_name_attr_prefix = options.control_elem_name_attr_prefix || '';
    this.module_id = options.module;
    this.value_mapping = val;
    this.is_value_mapping = options.is_value_mapping || false;
    this.field_value = this.is_value_mapping ? this.getFieldValue(field.custom, field.name, val) || '' : val;
    this.default = field.default;
    this.custom = field.custom;									// Is custom field or default field // -
    this.date_only = options.date_only || false;
    this.editable = !options.read_only_form && ((field.editable === undefined) ? true : field.editable);
    this.lookupFieldRequest = {};
    this.applyCharacterLimitForUrl = options.applyCharacterLimitForUrl;

    this.lookupId = `${this.control_elem_name_attr_prefix}_${this.config_id}_custom_fields_${this.name}`;
    this.name = `${field.custom ? 'custom_fields_' : ''}${this.name}`;
    this.element_id = field.id || field.name || "";
    field.displayId = this.config_id ? (this.config_id + '_' + field.id) : field.id;
    if (this.required) {
      this.element_class += " required ";
    }
  },
  init_cf: function (feed_json, options, val) {
    this.initialize_fields(feed_json, options, val);
    var construct_input_options = {
      "custom_text"            : { class_name: "field text", input_type: "text" },
      "custom_email"           : { class_name: "field text", input_type: "email" },
      "custom_paragraph"       : { class_name: "field paragraph", input_type: "textarea" },
      "custom_big_number"      : { class_name: "field number", input_type: "text" },
      "custom_decimal"         : { class_name: "field decimal", input_type: "text" },
      "custom_checkbox"        : { class_name: "field checkbox", input_type: "checkbox" },
      "custom_number"          : { class_name: "field number", input_type: "text" },
      "custom_url"             : { class_name: "field url", input_type: "url" },
      "custom_url_set"         : { class_name: "field url_set", input_type: "url" },
      "custom_phone_number"    : { class_name: "field number", input_type: "text" },
      "custom_static_rich_text": { class_name: "static_rich_text", input_type: "static_rich_text" },
      "custom_attachment"      : { class_name: "attachment", input_type: "file" },
      "custom_radio"           : { class_name: "field radio_group", input_type: "radio" },
    };
    var fieldType;
    if (options.custom_text_wrapper != undefined) {
      fieldType = options.custom_text_wrapper + '_' + feed_json.type;
    } else {
      fieldType = feed_json.type;
    }
    switch (fieldType) {
      case "custom_dropdown":
      case "custom_dropdown_blank":
      case "custom_multi_select_dropdown":
        this.construct_dropdown_field(feed_json);
        break;
      case "custom_lookup_bigint":
      case "custom_multi_lookup":
        this.construct_dropdown_field(feed_json, options);
        break;
      case "custom_auto_complete":
        this.construct_dropdown_field(feed_json);
        break;
      case "custom_date_time":
      case "custom_date":
        this.construct_date_time_field(feed_json, this.field_value);
        break;
      case "custom_static_rich_text":
        this.constructContentField(construct_input_options[fieldType], feed_json)
        break;
      case 'custom_radio':
        this.construct_radio_field(feed_json, construct_input_options[fieldType]);
        break;
      case "custom_attachment":
        this.construct_attachment_field(feed_json, construct_input_options[fieldType]);
        break;
      case 'custom_section':
        this.construct_section_field(feed_json);
        break;
      default: // custom_text, custom_email, custom_paragraph, custom_big_number, custom_decimal, custom_checkbox
        this.construct_input_field(feed_json, construct_input_options[fieldType]);
        break;
    }
    if (this.return_element)
      return parent_div;
  },
  set_column_class: function (feed_json, parent_div) {
    const gridColCount = 2;
    let columnClass;
    if (feed_json.field_options.col_span == 2) {
      columnClass = 'single-field';
    } else {
      const colNo = ((feed_json.field_options.position - 1) % gridColCount) + 1;
      columnClass = `col-${colNo}`;
    }
    parent_div.addClass(columnClass);
  },
  set_parent_div: function (feed_json) {
    parent_div = jQuery("<" + this.main_element_type + " />");
    parent_div.addClass(this.parent_div_class).addClass((this.custom || !this.default) ? 'custom-field' : 'default-field');
    if (this.custom_field_options.isTwoColumnLayout) {
      this.set_column_class(feed_json, parent_div);
    }
    parent_div.attr('data-field-section', this.config_id + '~' + feed_json.name);
    parent_div.data('type', feed_json.type);
  },
  construct_label: function (feed_json) {
    // Appends the file size limit for attachment fields
    if (feed_json.type === 'custom_attachment') {
      feed_json.label = feed_json.label + ' ' + I18n.t('portal.attachments.file_size_limit', { attachment_limit: this.custom_field_options.maxAttachmentLimit });
    }
    label_ele = jQuery("<label />").addClass(this.label_class).text(this.unescapeHtml(feed_json.label));
    label_ele.attr("for", feed_json.displayId || this.element_id);
    if (feed_json.field_options && feed_json.field_options.isSection !== "true" && feed_json.field_options.dependent === "true" && this.level === 1) {
      label_ele.attr('id', 'label_' + (feed_json.displayId || this.element_id));
    }
    if (this.show_required_star) {
      label_ele.append("<sup class='required_star'>*</sup>");
    }
    label_parent = jQuery("<div />").addClass(this.label_parent_class);
    label_ele.attr('data-field-label', this.config_id + '~' + feed_json.name);
  },
  set_element_id: function (feed_json, element) {
    if (this.element_id) {
      element.attr("id", feed_json.displayId || this.element_id);
    }
    element.attr('data-field-name', this.config_id + '~' + feed_json.name);
  },
  constructContentField: function (construct_options, feed_json) {
    this.parent_div_class += " ";
    if (this.config_id) {
      this.parent_div_class += construct_options.class_name;
    }
    this.set_parent_div(feed_json);
    var element_parent = document.createElement('div');
    element_parent.setAttribute('role', 'article');
    element_parent.className = this.element_parent_class;
    var sanitizedHtml = DOMPurify.sanitize(feed_json.label);
    element_parent.innerHTML = unescapeHtml(sanitizedHtml).replace(/&#61;/g, '=').replace(/&#34;/g, '"');
    parent_div.append(element_parent);
    parent_div.appendTo(this.container);
  },
  construct_input_field: function (feed_json, construct_options) {
    class_name = construct_options.class_name;
    input_type = construct_options.input_type;
    this.parent_div_class += " ";
    if (this.config_id) {
      this.parent_div_class += class_name;
    }
    this.set_parent_div(feed_json);

    this.construct_label(feed_json);

    var element = null;
    switch (input_type) {
      case "textarea":
        element = jQuery("<textarea autocomplete='off' class='paragraph'/>");
        rows = feed_json.field_options ? (feed_json.field_options.rows || 5) : 5;
        element.attr("rows", rows);
        break;
      case "checkbox": element = jQuery("<input type='checkbox' class='checkbox field'/>"); break;
      case "url":
        element = jQuery("<input type='url' class='url field' autocomplete='off'/>");
        if (this.applyCharacterLimitForUrl) {
          element.addClass('url_char_limit');
        }
        break;
      case "email": element = jQuery("<input type='email' class='email field' autocomplete='email'/>"); break;
      case "number": element = jQuery("<input type='number' class='number field' autocomplete='off'/>"); break;
      default:
        element = jQuery("<input type='text' autocomplete='off'/>").addClass(class_name);
    }
    element.data('fieldOptions', JSON.stringify(feed_json));
    element.addClass(this.element_class);
    if (this.required) {
      element.attr("aria-required", true);
    }
    if (input_type !== "checkbox") {
      element.val(this.field_value);
      element.attr("placeholder", this.placeholder);
    }
    else {
      element.prop("checked", !!this.field_value);
    }

    element.attr("name", this.name);
    this.set_element_id(feed_json, element);

    if (!this.editable || feed_json.disabled) {
      element.attr("disabled", true);
    }
    element_parent = jQuery("<div />").addClass(this.element_parent_class);
    element_parent.append(element);
    label_parent.append(label_ele);

    if (input_type !== "checkbox") {
      parent_div.append(label_parent);
      parent_div.append(element_parent);
    }
    else {
      parent_div.append(element_parent);
      parent_div.append(label_parent);
    }
    parent_div.appendTo(this.container);

    var self = this;
    element.data('previousValue', element.prop('checked'));
    element.data('container', self.container);
    if (input_type === 'checkbox' && feed_json.onFieldChange) {
      element.on('change', function (event, ignore_values) {
        var field = jQuery(this);
        var currentValue = field.prop('checked');
        var previousValue = field.data('previousValue');
        field.data('previousValue', currentValue);
        feed_json.onFieldChange(previousValue, currentValue, { field: feed_json, container: field.data('container'), element: element });
      });
      
      if (this.field_value) {
        element.trigger('change');
      }
    }

  },
  construct_date_time_field: function (feed_json, date_time_val) {
    this.parent_div_class += " date ";
    this.set_parent_div(feed_json);
    this.construct_label(feed_json);
    var date_time_box = jQuery("<div class='date-time-box date-time-picker' />").addClass(this.element_parent_class);
    this.placeholder = getDateFormat("datetime_placeholder").toUpperCase();
    var element = jQuery("<input type='text' class='hasDatePicker date' size='30' placeholder='" + this.placeholder + "' />");
    var time_element;

    this.name = `${feed_json.custom ? 'custom_fields_' : ''}${feed_json.name}_date`;
    element.attr("name", this.name);
    this.set_element_id(feed_json, element);
    if (feed_json.field_options && feed_json.field_options.date_only !== "true") {
      time_element = jQuery("<input type='hidden' class='datetimepair time timepicker' size='30' placeholder='HH:MM' style='display:none'/>");
      if (this.element_id) {
        time_element.attr("id", (feed_json.displayId || this.element_id) + "_time");
      }
      date_time_box.addClass('datetimepair');
      element.addClass('datetimepair');
    }
    else {
      time_element = jQuery("<input type='hidden' class='support-time' size='30' placeholder='HH:MM' style='display:none'/>");
    }

    this.name = `${feed_json.custom ? 'custom_fields_' : ''}${feed_json.name}_time`;
    time_element.attr("name", this.name);
    if (this.required) {
      element.addClass("required");
      element.attr("required", true);
      element.attr("aria-required", true);
    }
    if (this.disabled || !this.editable) {
      element.attr("disabled", true);
      element.attr("aria-disabled", true);
      time_element.attr("disabled", true);
      time_element.attr("aria-disabled", true);
    }
    if (date_time_val) {
      var localDateTime = DateUtils.parseIsoToUserTimezoneDateTime(date_time_val);
      element.val(localDateTime.date);
      if (feed_json.field_options && feed_json.field_options.date_only !== "true") {
        time_element.val(localDateTime.time);
      }
    }

    if (this.date_only) {
      time_element.attr("disabled", true);
      time_element.attr("aria-disabled", true);
    }

    element.attr('data-field-name', this.config_id + '~' + feed_json.name);
    time_element.attr('data-field-name', this.config_id + '~' + feed_json.name);
    element.appendTo(date_time_box);
    date_time_box.append(time_element);
    label_parent.append(label_ele);
    parent_div.append(label_parent);
    parent_div.append(date_time_box);
    parent_div.appendTo(this.container);
    DatePicker(date_time_box[0]);
  },

  construct_auto_complete: function (feed_json, options) {
    var self = this;
    var maskElement, clearButton, idValues = [], valueList = [];
    this.parent_div_class += " autocomplete_dropdown";
    var lookupAutoSearchUrl = '/lookup_choices';
    var moduleId = options && options.module;
    var actorId = options && options.actorId; //for eob portal
    this.set_parent_div(feed_json);
    this.construct_label(feed_json);
    element = jQuery("<div></div>");
    clearButton = jQuery("<button class='lookup-field-clear hide' href='#'>" + I18n.t("portal.common.clear") + "</button>");
    this.set_element_id(feed_json, element);
    element.data('dataSource', feed_json.field_options.data_source);
    element.attr('disabled', feed_json.disabled || !this.editable);
    maskElement = jQuery('<input class="autocomplete-mask-element" type="hidden"/>');
    maskElement.attr('disabled', feed_json.disabled || !this.editable);
    element.append(maskElement);
    element_parent = jQuery("<div />").addClass(this.element_parent_class);
    element_parent.append(element);
    var creationContext = this;

    if (options && options.isIframe) {
      lookupAutoSearchUrl = "/fd_integration/lookup_choices?" + options.iframe_query;
    } else if (PORTAL.is_guest_user) {
      lookupAutoSearchUrl = API_URLS.guest_portal.lookup_choices;
    }

    if (feed_json.type === "custom_multi_lookup" && !(feed_json.field_options && feed_json.field_options.data_source === '1')) {
      element.append('<div id="multi-lookup-dropdown_' + feed_json.name + '"></div>');
    }
    else
      element_parent.append(clearButton);

    label_parent.append(label_ele);
    parent_div.append(label_parent);
    parent_div.append(element_parent);
    parent_div.appendTo(this.container);

    function fieldsValuesForCondition(feed_json) {
      var lookupFieldCondition = feed_json.field_options.conditions;
      if (typeof lookupFieldCondition === 'string') {
        lookupFieldCondition = JSON.parse(lookupFieldCondition);
      }

      var fields = [],
        fieldValueHash = {},
        level;

      if (
        lookupFieldCondition !== undefined &&
        lookupFieldCondition.requester &&
        lookupFieldCondition.agent
      ) {
        fields = lookupFieldCondition.agent.filter(
          function (x) {
            return x.parent_value === "item_fields";
          }
        );

        fields.concat(
          lookupFieldCondition.requester.filter(
            function (x) {
              return x.parent_value === "item_fields";
            }
          )
        );

        fields.each(
          function (field) {
            fieldValueHash[field.value] =
              jQuery("[data-field-name ='" + feed_json.config_id + "~" + field.value + "'] input").val() ||
              jQuery("[data-field-name ='" + feed_json.config_id + "~" + field.value + "']").val();

            var fieldElement = jQuery("[data-field-section ='" + feed_json.config_id + "~" + field.value + "']");
            if (fieldElement.hasClass('radio_group')) {
              fieldValueHash[field.value] = fieldElement.find(`input:checked`).val();
            } else if (fieldElement.hasClass('attachment')) {
              fieldValueHash[field.value] = fieldElement.find('.attachment-item[data-file-id]')
                .map(function () {
                  return $(this).data('file-id');
                }).get().join(',');
            }

            if (field.nested_rules !== undefined) {
              parent_field = jQuery("[data-field-name ='" + feed_json.config_id + "~" + field.value + "']").parent();
              level = 1;

              field.nested_rules.each(
                function (nf) {
                  level = level + 1;
                  fieldValueHash[nf.name] = parent_field.find('.level_' + level + ' select').val();
                }
              )
            }
          }
        );
      }

      return fieldValueHash;
    }

    function getRequestObj(term, feed_json) {
      var config_id = jQuery('.power-select-trigger.focussed').closest('[data-field-name]').attr('data-field-name').split('~')[0];
      var effectiveFeedJson = jQuery.extend(true, feed_json, { config_id: config_id || creationContext.config_id });
      //if not a lookup source send the link from default link
      if (!(effectiveFeedJson.type === 'custom_lookup_bigint' || effectiveFeedJson.type === "custom_multi_lookup")) {
        return {
          q: term, // search term
        };
      } else {
        return {
          q: term,
          field_name: effectiveFeedJson.name,
          form_id: actorId || effectiveFeedJson.form_id,
          module: moduleId,
          field_hash: fieldsValuesForCondition(effectiveFeedJson) || {}
        }
      }
    }
    var minInput = 2;
    if (feed_json.field_options.bo_id !== undefined) {
      minInput = 0;
    }
    var autoCompleteOptions = {
      placeholder: feed_json.placeholder || (feed_json.type === 'custom_lookup_bigint' && feed_json.field_options && feed_json.field_options.data_source === '1') ? "..." : I18n.t("portal.catalog_item.search_placeholder", { min_char: 2 }),
      minCharToSearch: minInput,
      ajax: {
        //if not a lookup source send the link from default link
        url: feed_json.type === 'custom_lookup_bigint' ? lookupAutoSearchUrl : feed_json.link,
        method: 'GET',
        data: function (term) {
          return getRequestObj(term, feed_json)
        },
        beforeSend: function (xhr) {
          if (creationContext.lookupFieldRequest[feed_json.name]) {
            creationContext.lookupFieldRequest[feed_json.name].abort();
            creationContext.lookupFieldRequest[feed_json.name] = false;
          }
          creationContext.lookupFieldRequest[feed_json.name] = xhr;
        }
      },
      addFreeText: false
    };

    if (feed_json.type === 'custom_lookup_bigint') {
      autoCompleteOptions.escapeMarkup = true;
      autoCompleteOptions.customLookup = feed_json.field_options.data_source.includes('bo_');
      if (feed_json.field_options && feed_json.field_options.bo_id) {
        autoCompleteOptions.preFetchOptions = true;
      }
    }

    autoCompleteOptions.templateData = function (data) {
      var filteredData = data.results;
      //Response from server should be in the format: {results : [{id: "1", text: "test"},{id: "2", text: "test21"}]}
      return filteredData.map(function (result) {
        var asset_lookup_text =
          "<div>{value}" +
          "<div class='asset-look-up-value'>" +
          "<label>{asset_tag_label} :</label> <span>{asset_tag}</span>" +
          "<label>{serial_number_label} :</label> <span>{serial_number}</span>" +
          "</div>" +
          "</div>";

        asset_lookup_text = asset_lookup_text
          .replace('{value}', result.value)
          .replace('{asset_tag_label}', I18n.t("portal.catalog.asset_tag"))
          .replace('{asset_tag}', result.asset_tag || '-')
          .replace('{serial_number_label}', I18n.t("portal.catalog.serial_number"))
          .replace('{serial_number}', result.serial_number || '-');

        result['text'] = (feed_json.type === 'custom_lookup_bigint' && (result['serial_number'] || result['asset_tag'])) ? asset_lookup_text : self.escapeHtml(result['value']);
        result['val'] = result['value'];
        result['displayText'] = result.value;
        delete result['value'];
        return result;
      });
    }

    // For lookup fields we will be storing the ids separately in hidden input field.
    jQuery(element).on('change update', function () {
      var el = jQuery(this);
      var is_multi_lookup = el.closest('.custom_multi_lookup').length;
      var capturedValue = el.powerselect('value') && el.powerselect('value').id;
      if (is_multi_lookup) { // for remote multi lookup
        capturedValue = el.powerselect('value')
      }
      el.find('input.autocomplete-mask-element').val(capturedValue);

      var inputValueSelector = is_multi_lookup ? 'input.autocomplete-mask-element' : 'input[type="text"]:not(.autocomplete-mask-element)';
      el.find(inputValueSelector).valid();

      if (el.attr('disabled') && el.find('input.autocomplete-mask-element').attr('disabled')) return;

      // When user did not select any value, previous value is restored in the powerselect component on closing 
      // To validate this again, we are adding the same validation on closing the component as well
      if (!this.getAttribute('data-validate-on')) {
        this.setAttribute('data-validate', true);
        this.setAttribute('data-validate-on', '[name="' + el.find(inputValueSelector).attr('name') + '"]');
      }

      capturedValue && clearButton.removeClass('hide');
    });

    clearButton.on('click', function (event) {
      event.preventDefault();
      var parentEl = $(this).parent();
      jQuery(parentEl.find('[data-power-select-id]')).powerselect('clear');
      parentEl.find('.search-select, .autocomplete-mask-element').val('');
      parentEl.find('input[type="text"]:not(.autocomplete-mask-element)').valid();
      clearButton.addClass('hide');
    });

    // set name attribute required, before setting any selcted value to powerselect control
    function setNameAttr() {
     element.find('.search-select') .attr({
          'name':'lookup-field-' + self.lookupId + '-' + element.attr('data-power-select-id')
        })
    }

    if (feed_json.type === "custom_multi_lookup" && !(feed_json.field_options && feed_json.field_options.data_source === '1')) {
      var minInput = 2;
      if (feed_json.field_options.bo_id !== undefined) {
        minInput = 0;
      }

      var remoteMultiLookupOptions = {
        el: document.getElementById("multi-lookup-dropdown_" + feed_json.name),
        multiselect: true,
        addFreeText: false,
        getOptIDs: true,
        placeholder: I18n.t("portal.catalog_item.search_placeholder", { min_char: 2 }),
        minCharToSearch: minInput,
        customLookup: feed_json.field_options.data_source.includes('bo_'),
        ajax: {
          url: lookupAutoSearchUrl,
          method: 'GET',
          data: function (term) {
            return getRequestObj(term, feed_json)
          }
        },
        templateData: function (data) {
          var filteredData = data.results;
          return filteredData.map(function (result) {
            var asset_lookup_text = "<div>" + result.value + " <div class='asset-look-up-value'><label>" + I18n.t("portal.catalog.asset_tag") + " :</label> <span>" + (result.asset_tag || '-') + "</span> <label> " + I18n.t("portal.catalog.serial_number") + " :</label> <span>" + (result.serial_number || '-') + "</span></div></div>";
            result['text'] = (feed_json.type === 'custom_multi_lookup' && (result['serial_number'] || result['asset_tag'])) ? asset_lookup_text : self.escapeHtml(result['value']);
            result['val'] = result['value'];
            result['displayText'] = result.value;
            delete result['value'];
            return result;
          });
        }
      };
      if (feed_json.type === 'custom_multi_lookup') {
        remoteMultiLookupOptions.escapeMarkup = true;
        if (feed_json.field_options && feed_json.field_options.bo_id) {
          remoteMultiLookupOptions.preFetchOptions = true;
        }
      }
      if (this.field_value instanceof Array) {
        this.field_value.forEach(function (value) {
          if (typeof value === 'object') {
            idValues.push(value.id);
            valueList.push(value.name);
          }
        })
      }

      jQuery(element).powerselect(remoteMultiLookupOptions);
      setNameAttr();
      if (idValues.length && valueList.length) {
        jQuery(element).powerselect('setMultiSelectSearchValue', idValues, valueList);
      }
      maskElement.attr('type', 'text').addClass('hide');
    }
    else {
      autoCompleteOptions.value = this.field_value  && this.field_value.name || '';
      jQuery(element).powerselect(autoCompleteOptions);
      setNameAttr();
      if (typeof this.field_value === 'object') {
        jQuery(element).powerselect('setSearchFieldValue', {
          id: this.field_value.id,
          text: this.field_value.name,
          val: this.field_value.name
        });
      }
    }
    maskElement.attr("name", this.name);
    element.find('input[type="text"]').attr("id", this.lookupId).addClass(this.element_class + ' autocomplete_field');
    element.find('.search-select').attr({
      'disabled': feed_json.disabled || !this.editable
    })
  },

  construct_section_field: function (feed_json) {
    const self = this;
    this.set_parent_div(feed_json);
    this.construct_label(feed_json);

    var element = jQuery("<div class='section' />");

    element.data('fieldOptions', JSON.stringify(feed_json));
    element.addClass(this.element_class);

    element.attr("name", this.name);
    this.set_element_id(feed_json, element);

    element_parent = jQuery("<div />").addClass(this.element_parent_class);
    element_parent.append(element);
    label_parent.append(label_ele);

    parent_div.append(label_parent);
    parent_div.append(element_parent);
    parent_div.appendTo(this.container);

    if (feed_json.fields.length) {
      const new_dep_options = jQuery.extend(true, {}, (this.custom_field_options || {}));
      new_dep_options.container = element;
      jQuery.each(feed_json.fields, function (index, field) {
        if (new_dep_options.includeWrapperElem) {
          var wrapperElem = jQuery("<div />").attr('id', field.name).addClass(new_dep_options.wrapper_classes);
          wrapperElem.appendTo(element);
          new_dep_options.container = wrapperElem;
        }
        DynamicFormBuilder.init_cf(field, new_dep_options, self.value_mapping);
      });
    }
  },

  construct_dropdown_field: function (feed_json, options) {

    var is_multiselect_field = (feed_json.type === "custom_multi_select_dropdown" || feed_json.type === "custom_multi_lookup");
    this.parent_div_class += " dropdown ";
    var self = this, optionElement, valueList = [];
    var lookupLocations = options && options.location_lf_options;
    feed_json.value = this.field_value;

    this.set_parent_div(feed_json);
    this.construct_label(feed_json);
    var element = jQuery("<select class='power-select field'/>").addClass(this.element_class);

    if (is_multiselect_field) {
      element.attr("multiple", "multiple");
    }

    element.attr("name", this.name);
    element.attr("data-validate", true);
    this.set_element_id(feed_json, element);
    if (this.required) {
      element.attr('required', true);
      element.attr('aria-required', true);
    }
    element.data('fieldOptions', JSON.stringify(feed_json));
    var choices = feed_json.choices || [];
    if ((feed_json.type === "custom_lookup_bigint" || feed_json.type === "custom_multi_lookup") && !lookupLocations) {
      element.append("<option >" + I18n.t("js_translations.lookup_fields.select_txt") + " " + feed_json.label + "</option>")
    }

    if (typeof (lookupLocations) !== 'undefined' && typeof (feed_json.field_options.data_source) !== 'undefined' && feed_json.field_options && feed_json.field_options.data_source !== "1") {
      this.construct_auto_complete(feed_json, options);
      return false;
    }

    if (feed_json.field_options && feed_json.field_options.isSection !== "true" && feed_json.field_options.dependent === "true") {
      parent_div.addClass('nested_field');
      element.addClass('nested_field');
      if (this.selected_choice) {
        choices = [];
        var choice_ids = this.selected_choice.dependent_ids.choice;
        jQuery.each(feed_json.choices, function (index, choice) {
          if (jQuery.inArray(choice.id, choice_ids) !== -1) {
            choices.push(choice);
          }
        });
      }
      if (this.level === 1) {
        parent_div.attr('role', 'group').attr('aria-labelledby', 'label_' + (feed_json.displayId || this.element_id));
      }
      if (!choices.length && this.level > 1) {
        jQuery(this.parent_field).siblings(".dropdown").remove();
        return //Do not show 3rd nested field (or above in future) when there are no options to show
      }
    }

    if (this.dropdown_blank && !this.show_only_options && !is_multiselect_field) {
      element.append("<option value=''> ... </option>");
    }

    if (lookupLocations && feed_json.field_options && feed_json.field_options.data_source === "1") {
      var NestedLevelOptions = ""
      function fetchLevel(lookupLocations) {
        lookupLocations.forEach(function (location, k) {
          NestedLevelOptions += "<option value=" + location.metadata.id + " class='level" + location.metadata.level + "'>" + location.metadata.name + "</option>";
          if (typeof (location.children) !== 'undefined') {
            fetchLevel(location.children)
          }
        })
      }
      fetchLevel(lookupLocations);
      element.append(NestedLevelOptions);
      if (feed_json.value && (feed_json.type === "custom_lookup_bigint" || feed_json.type === "custom_multi_lookup")) {
        if (!(feed_json.value instanceof Array)) {
          feed_json.value = [feed_json.value];
        }
        feed_json.value = feed_json.value.map(function (value) {
          return typeof value === 'object' ? value.id : value;
        })
      }
    } else {
      if (is_multiselect_field && typeof self.field_value == 'string') {
        self.field_value = self.field_value.split(",");
      }
      jQuery.each(choices, function (index, choice) {
        var choice_value = choice.id, selected = false;
        if (is_multiselect_field) {
          jQuery.each(self.field_value, function (index, val) {
            if ((val.id || val) === choice_value) {
              selected = true;
              valueList.push(choice_value);
            }
          });
        }

        optionElement = jQuery("<option>");
        optionElement.text(unescapeHTMLEntities(choice.name || choice.label || choice.value));

        optionElement.val(choice_value);
        if (self.config_id) {
          optionElement.attr("data-id", self.escapeQuotes(choice.id));
        }
        optionElement.attr("data-value", choice.value);
        if (self.name === 'user[location_id]') {
          optionElement.addClass(choice.level);
        }
        if (selected) {
          optionElement.attr('selected', true);
        }
        element.append(optionElement);
      });
    }

    if (feed_json.disabled || !this.editable) {
      element.attr("disabled", true);
    }
    if (this.placeholder && !this.dropdown_blank) {
      element.append("<option value='' class='placeholder'>" + this.placeholder + "</option>");
    }
    element_parent = jQuery("<div />").addClass(this.element_parent_class);
    if (this.config_id) { //Handling for nested fields in chatbot
      element_parent.data("config_id", this.config_id);
    }
    element_parent.append(element);
    if (feed_json.value) {
      element.val(feed_json.value);
    }

    if (feed_json.type === "custom_auto_complete") {
      // do the rel livequery handling externally
      element_parent.find('select').after("<a class='icon-info' rel='system-data-prefill-popover' data-field-name='" + feed_json.name + "'></a>");
    }

    label_parent.append(label_ele);
    parent_div.append(label_parent);
    parent_div.append(element_parent);

    if (this.selected_choice) {
      jQuery(this.parent_field).siblings(".dropdown").remove();
      parent_div.addClass("level_" + this.level);
      parent_div.addClass(this.child_dropdown_class);
      parent_div.insertAfter(jQuery(this.parent_field).next());
    }
    else {
      parent_div.appendTo(this.container);
    }

    if (is_multiselect_field && valueList.length) {
      element.powerselect({ valueList: valueList });
    } else {
      element.powerselect();
    }

    var _self = this;

    var selectedValue = element.powerselect('value');
    var previousValue = is_multiselect_field ? selectedValue.slice() : selectedValue.val;
    element.data('previousValue', previousValue);
    element.data('container', _self.container);

    if (feed_json.field_options && feed_json.field_options.isSection !== "true" && feed_json.field_options.dependent === "true") {
      element.on('change', function (event, ignore_values) {
        if (feed_json.fields && feed_json.fields[0]) {
          var selected_value_id = jQuery(this).children(":selected").attr("data-id");
          if (typeof (selected_value_id) == "undefined") {
            jQuery(this).siblings(_self.main_element_type + '.nested_field').remove();
          }
          else {
            var levelIndicator = jQuery(this).parents(".nested_field").attr("class").split("level_")[1];
            var new_level = levelIndicator ? parseInt(levelIndicator[0]) + 1 : 2;
            var new_dep_options = jQuery.extend(true, {}, (_self.custom_field_options || {}));
            new_dep_options.parent_field = jQuery(this).siblings('.power-select-container');
            new_dep_options.return_element = true;
            new_dep_options.level = new_level;
            if (jQuery(this).parent().data("config_id")) { // Handling nested fields in chatbot
              new_dep_options.config_id = jQuery(this).parent().data("config_id");
            }

            jQuery.each(feed_json.choices, function (index, obj) {
              if (obj.id == self.unEscapeQuotes(selected_value_id)) {
                new_dep_options.selected_choice = obj;
                return true;
              }
            });
            var values_map;
            values_map = ignore_values === undefined ? {} : _self.field_value;
            var child_field_dd = DynamicFormBuilder.init_cf(feed_json.fields[0], new_dep_options, _self.value_mapping);
            jQuery(child_field_dd).find("select").powerselect();

          }
        }
      });
    }
    else if (feed_json.field_options && feed_json.field_options.isSection === "true") {
      if (!this.options_wrapper) {
        //Custom Field Rendering Page
        if (feed_json.field_options && feed_json.field_options.section_info.length) {
          feed_json.field_options.section_info = JSON.parse(feed_json.field_options.section_info);
          element.on("change", function (event, ignore_values) {
            var selectedId = jQuery(this).find(":selected").attr("data-value");
            var parent = jQuery(this).parents(".custom-field").first();
            jQuery(".field_placeholder_" + feed_json.displayId).remove();
            if(!selectedId) {
              return;
            }
            var selectedIdMod = selectedId.replace(/\ /g, '_');
            feed_json.field_options.section_info.each(function (secVal, ind) {
              if (jQuery.inArray(selectedId, secVal.sectionChoices) != -1) {
                if (secVal.sectionFields.length) {
                  var placeholderDiv = jQuery("<div class='field_placeholder_" + self.escapeQuotes(feed_json.displayId) + " " + self.escapeQuotes(selectedIdMod) + "'></div>");
                  placeholderDiv.insertAfter(parent);
                  var reqFields = [];
                  secVal.sectionFields.each(function (sectionField) {
                    feed_json.fields.each(function (field) {
                      if (field.id === sectionField) {
                        reqFields.push(field);
                        return false;
                      }
                    });
                  });
                  var new_dep_options = jQuery.extend(true, {}, (_self.custom_field_options || {}));
                  var values_map, newField;
                  new_dep_options.selected_choice = false;
                  new_dep_options.container = ".field_placeholder_" + feed_json.displayId + "." + selectedIdMod.replace(/[!"#$%&'()*+,\\./:;<=>?@[\]^`{|}~]/g, '\\$&');
                  if (jQuery(this).parent().data("config_id")) { // Handling nested fields in chatbot
                    new_dep_options.config_id = jQuery(this).parent().data("config_id");
                  }
                  new_dep_options.return_element = true;
                  values_map = ignore_values === undefined ? {} : _self.field_value;
                  reqFields.each(function (field, index) {
                    var isVisible;
                    if (!field.field_options)
                      isVisible = true;
                    else
                      isVisible = field.field_options.requester_can_edit !== 'false';

                    if (isVisible) {
                      newField = DynamicFormBuilder.init_cf(field, new_dep_options, _self.value_mapping);
                      newField.find("select").powerselect();
                    }

                  });
                }
              }
            }.bind(this));
          });
        }
      }
    }
    
    else if (feed_json.onFieldChange) {
      element.on('change', function (event, ignore_values) {
        var field = jQuery(this);
        var currentSelectedValue = field.powerselect('value')
        var currentValue = is_multiselect_field ? currentSelectedValue.slice() : currentSelectedValue.val;
        var previousValue = field.data('previousValue');
        field.data('previousValue', currentValue);
        feed_json.onFieldChange(previousValue, currentValue, { field: feed_json, container: field.data('container'), element: element });
      });
      
    }

    if (feed_json.value) {
      element.trigger('change');
    }
  },
  construct_radio_field: function (feed_json, options) {
    var self = this;
    this.parent_div_class += " " + options.class_name;
    this.set_parent_div(feed_json);

    this.construct_label(feed_json);
    label_parent.append(label_ele);
    parent_div.append(label_parent);

    var element = jQuery("<div class='radio-fields-wrapper' />").addClass(this.element_class);
    element.attr("data-validate", true);
    this.set_element_id(feed_json, element);

    var choices = feed_json.choices || [];
    jQuery.each(choices, function (index, choice) {
      var choiceId = `${feed_json.displayId}_${choice.id}`;
      var radioOptionElement = jQuery("<div class='radio-field'/>");
      var radioOptionInput = jQuery("<input type='radio' class='radio' />").attr('id', choiceId).val(choice.id).attr('name', self.name).addClass(self.element_class);

      // Set checked state based on field value
      if (self.field_value && (self.field_value == choice.id)) {
        radioOptionInput.prop('checked', true);
      }

      if (!self.editable || feed_json.disabled) {
        radioOptionInput.attr("disabled", true);
      }
      var radioOptionLabel = jQuery("<label />").text(self.unescapeHtml(choice.name || choice.label || choice.value)).attr('for', choiceId);

      radioOptionElement.append(radioOptionInput);
      radioOptionElement.append(radioOptionLabel);
      element.append(radioOptionElement);
    });

    element_parent = jQuery("<div />").addClass(this.element_parent_class);
    element_parent.append(element);

    parent_div.append(element_parent);
    parent_div.appendTo(this.container);
  },
  construct_attachment_field: function (feed_json, options, val) {
    this.parent_div_class += " " + options.class_name;
    this.set_parent_div(feed_json);
    this.construct_label(feed_json);
    label_ele.attr('for', '');
    label_parent.append(label_ele);
    parent_div.append(label_parent);
    var requiredText = this.required ? 'required' : '';
    var acceptedFileTypes = (JSON.parse(feed_json.field_options.formserv_accepted_file_types) || []);
    acceptedFileTypes = normalizeAcceptedAttachmentFormats(acceptedFileTypes);
    var element = '<div class="attachment-info hide">'
      + '<span class="attachment-count-wrapper"><span class="attachment-count" aria-live="assertive" aria-atomic="true">' + I18n.translate('js_translations.multifile_attachments.uploaded_files') + ': <span class="attachment-count-number">0</span></span></span>'
      + '<button type="button" class="remove-all" aria-label="' + I18n.translate('js_translations.multifile_attachments.remove_all') + '">' + I18n.translate('js_translations.multifile_attachments.remove_all') + '</button>'
      + '</div>'
      + '<div class="attachment-list" aria-live="assertive" aria-atomic="true"></div>'
      + '<label for="' + feed_json.id + '">'
      + '<img src="/images/portal_v2/file.svg" class="file-icon" aria-hidden="true"></i>'
      + I18n.translate('portal.attachments.attachment_placeholder')
      + '<input ' + (!this.editable ? 'disabled' : '') + ' type="file" name="' + feed_json.id + '" class="attachment-input ' + requiredText + ' hide" multiple="" id="' + feed_json.id + '" accept="' + acceptedFileTypes.map(function (extension) { return '.' + extension.trim() }).join(',') + '">'
      + '</label>';
    var hintText = '<label class="attachment-hint-text">' + (feed_json.hint || '') + '</label>';

    element_parent = jQuery('<div />').addClass(this.element_parent_class + ' attachment-input ' + requiredText).attr('id', 'attachment-input-' + feed_json.id);
    
    // Add disabled attribute to attachment-input container when not editable and no files uploaded
    if (!this.editable && (!this.field_value || this.field_value.length === 0)) {
      element_parent.attr('disabled', true);
    }
    
    element_parent.append(element);
    parent_div.append(element_parent);
    parent_div.append(hintText);
    if (this.options_wrapper && this.editable) {
      parent_div.append(this.deleteWrapper);
    }
    if (!this.replace_container) {
      parent_div.appendTo(this.container);
    }

    var attachmentAPIPath = PORTAL.is_guest_user ? API_URLS.guest_portal.attachments : (API_V2_PATH + '/itil_attachments');
    if (typeof jQuery.fn.attachmentUpload === 'function') {
      jQuery('#attachment-input-' + feed_json.id).attachmentUpload({
        fieldName: feed_json.name + '[]',
        config_id: this.config_id || '',
        onAttachmentChange: this.custom_field_options.onAttachmentChange,
        maxFiles: +feed_json.field_options.formserv_maximum_number_of_files,
        maxFileSize: this.custom_field_options.maxAttachmentLimit * 1024 * 1024,
        acceptedFormats: acceptedFileTypes,
        uploadEndpoint: attachmentAPIPath,
        values: this.field_value || [],
        editable: this.editable,
        deleteInitialValuesFromServer: false
      });
    }
  },

  get_field_data: function (container) {
    var allFieldsData = [];
    var fieldData;
    var $field;
    jQuery.each(jQuery(container + ' .field'), function (index, field) {
      $field = jQuery(field);
      fieldData = JSON.parse($field.data('fieldOptions'));
      if (!$field.hasClass('power-select')) {
        fieldData.value = $field.val();
      } else {
        fieldData.value = $field.powerselect('value');
      }
      allFieldsData.push(fieldData);
    });
    return allFieldsData;
  },
  escapeQuotes: function (str) {
    return str ? str
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&apos;') : str;
  },
  unEscapeQuotes: function (str) {
    return str ? str
      .replace(/&quot;/g, '"')
      .replace(/&apos;/g, "'") : str;
  },
  escapeHtml: function (str) {
    var div = document.createElement('div');
    div.appendChild(document.createTextNode(str));
    return div.innerHTML;
  },
  unescapeHtml: function (escapedStr) {
    var div = document.createElement('div');
    div.innerHTML = escapedStr;
    var child = div.childNodes[0];
    return child ? child.nodeValue : '';
  },

  stripTrailingDate: function (str) {
    return str
    .replace(/_date(?=\]$)/, '') // removes _date if followed by ] at the end
    .replace(/_date$/, '');      // removes _date if at the very end
  },

  getFormFieldsWithValue: function (form) {
    var self = this;
    var formFields = form.find(':not(select[multiple], .hasDatePicker.date, .support-time, .datetimepair.time, .uploaded-attachment)').serializeArray();
    formFields = $.grep(formFields, function (obj) {
      return obj.name.indexOf('lookup-field-') !== 0;
    });

    // Include unchecked checkboxes in request DTO
    form.find('input[type=checkbox]:not(:checked)').each(function () {
      if (this.name) {
        formFields.push({ name: this.name, value: 'off' });
      }
    });

    // Include unchecked radio in request DTO
    var radioGroupNames = [];
    form.find('input[type=radio]').each(function () {
      var groupName = this.name;
      if (groupName && radioGroupNames.indexOf(groupName) === -1) {
        radioGroupNames.push(groupName);
        var radioWrapper = $(this).closest('.radio-fields-wrapper'); // find the selected radio within its siblings only
        var selected = radioWrapper.find(`input[type=radio][name="${groupName}"]:checked`);
        if (selected.length === 0) {
          formFields.push({ name: groupName, value: '' });
        }
      }
    });

    // format checkbox and multiselect autocomplete values
    formFields.forEach(function (keyValPair) {
      var fieldInput = form.find('[name="' + keyValPair.name + '"]');
      if (fieldInput.attr('type') === 'checkbox') {
        keyValPair.value = fieldInput.prop('checked'); // set value as true/false instead of on/off
      } else if (fieldInput.hasClass('autocomplete-mask-element') && fieldInput.hasClass('autocomplete_field')) {
        var value = fieldInput.val();
        keyValPair.value = value === '' ? [] : value.split(',');  // set value as an array ['1', '2'] instead of string '1,2'
      }
    });

    // get multiselect values from powerselect separately
    form.find('select[multiple]').each(function () {
      var field = jQuery(this);
      formFields.push({
        'name': field.attr('name'),
        'value': field.powerselect('value')
      });
    });

    // get date field values
    form.find('.hasDatePicker.date').each(function () {
      var dateField = jQuery(this);
      var dateFieldName = dateField.attr('name');
      var fieldName = dateFieldName.replace(/_date$/, '');
      var timeField = form.find(`[name="${fieldName}_time"].datetimepair.time`);

      var fieldName = self.stripTrailingDate(dateFieldName);
      var timeFieldName;
      // If brackets are present, insert _time before closing bracket
      if (/\]$/.test(fieldName)) {
        timeFieldName = fieldName.replace(/(\]?)$/, '_time$1');
      } else {
        timeFieldName = `${fieldName}_time`;
      }
      var timeField = form.find(`[name="${timeFieldName}"].datetimepair.time`);

      var date = Date.parseExact(dateField.val(), DateUtils.DATE_PARSE_STRING);
      var dateStr = date ? date.toString('yyyy-MM-dd') : null;
      var fieldValue;

      if (timeField.length && timeField.val() != '') {
        fieldValue = DateUtils.convertDateToIsoFormat(dateStr, timeField.val());
      } else {
        fieldValue = dateStr;
      }

      formFields.push({
        'name': fieldName,
        'value': fieldValue
      });
    });

    // get attachment field values
    form.find('.attachment-list').each(function () {
      var attachmentField = jQuery(this);
      var attachmentInputs = attachmentField.find('.uploaded-attachment');

      var attachmentIds = [];
      var attachmentFieldName;

      if (attachmentInputs.length) {
        attachmentInputs.each(function () {
          var attachmentInput = jQuery(this);
          attachmentFieldName = attachmentFieldName || attachmentInput.attr('name').replace(/\[\]$/, "");
          attachmentIds.push(attachmentInput.val());
        });

        var prefix = attachmentField.closest('.service-item-container').length !== 0 ? '' : 'custom_fields_';
        formFields.push({
          'name': `${prefix}${attachmentFieldName}`,
          'value': attachmentIds
        });
      }
    });

    return formFields;
  },

  prepareFormDataDTO: function (form) {
    var self = this;
    var formFields = this.getFormFieldsWithValue(form);

    // Convert form fields array to JSON object
    var formData = {
      custom_fields: {}
    };
    var customFieldPrefix = 'custom_fields_';
    $.each(formFields, function (_, field) {
      var fieldName = field.name;
      var isCustomField = fieldName.indexOf(customFieldPrefix) != -1;
      var fieldValue = field.value;
      fieldValue = self.isFieldValueEmpty(fieldValue) ? null : fieldValue;  // By default '' is sent as value for form fields, we need to send null in request DTO
      if (isCustomField) {
        fieldName = fieldName.replace(/^custom_fields_/, "");
        formData.custom_fields[fieldName] = fieldValue;
      } else {
        formData[field.name] = fieldValue;
      }
    });

    return formData;
  },

  getFieldValue: function (isCustomField, fieldName, formDataDTO) {
    if(!formDataDTO)
      return;
    if(isCustomField) {
      return formDataDTO.custom_fields && formDataDTO.custom_fields[fieldName];
    }
    return formDataDTO[fieldName];
  },

  isFieldValueEmpty: function (fieldValue) {
    return fieldValue === '' || (Array.isArray(fieldValue) && !fieldValue.length);
  },

  validateOptions: {
    ignore: ".custom_dropdown input, .ps-multiple input, .custom_multi_lookup .multiselect input, .attachment-input",

    errorPlacement: function (error, element) {
      if (element.prop("type") == "checkbox") {
        error.insertAfter(element.parent().next());
      }
      else if (element.hasClass("hasDatePicker") || element.hasClass("timepicker")) {
        error.insertAfter(element.closest('.date-time-box'));
      }
      else if (element.hasClass("power-select")) {
        error.insertAfter(element.parent());
      }
      else if (element.hasClass("autocomplete_field")) {
        error.insertAfter(element.parent().parent());
      }
      else if (element.hasClass("radio")) {
        error.insertAfter(element.parent().parent().parent());
      }
      else {
        error.insertAfter(element);
      }
    },
    invalidHandler: function (event, validator) {
      var firstElement = validator.errorList[0] && validator.errorList[0].element;
      if (firstElement) {
        if ($(firstElement).hasClass('autocomplete-mask-element')) {
          $(firstElement).parent().find('.search-select').focus();
        }
        else if ($(firstElement).hasClass('power-select') || $(firstElement).hasClass('timepicker')) {
          $(firstElement).siblings('.power-select').find('.power-select-trigger').focus();
        }
        else {
          $(firstElement).focus();
        }
      }
    },
    highlight: function (element, errorClass) {
      if ($(element).hasClass('hasDatePicker')) {
        $(element).parent().addClass(errorClass + "-date");
      }
      else if ($(element).hasClass('timepicker')) {
        $(element).parent().find('.timepicker-select > .power-select-trigger').addClass(errorClass + "-time");
      } else {
        $(element).parents('.custom-field:not(.custom_section)').addClass(errorClass + "-group");
      }
    },
    unhighlight: function (element, errorClass) {
      if ($(element).hasClass('hasDatePicker')) {
        $(element).parent().removeClass(errorClass + "-date");
      }
      else if ($(element).hasClass('timepicker')) {
        $(element).parent().find('.timepicker-select > .power-select-trigger').removeClass(errorClass + "-time");
      } else {
        $(element).parents('.custom-field:not(.custom_section)').removeClass(errorClass + "-group");
      }
    },
    showErrors: function (errorMap, errorList) {
      this.defaultShowErrors();
      errorList.forEach(function (error) {
        // Link error message with powerselect
        if (error.element.tagName === 'SELECT')
          jQuery(error.element).powerselect('validated');

        // Link error message with Timepicker
        else if (error.element.classList.contains('timepicker'))
          jQuery(error.element).trigger('invalid');
      });
    }
  },
  formatFieldType: function(fields) {
    return fields.map(field => {
      field.type = FORM_OPTIONS.field_type_map[field.type];
      if (field.fields && field.fields.length) {
        field.fields = this.formatFieldType(field.fields);
      }
      return field;
    });
  }
};
