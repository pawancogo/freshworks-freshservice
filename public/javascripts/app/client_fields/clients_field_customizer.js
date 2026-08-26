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
// based on other field manager files
// ToDo: Add support for nested field
// ToDo: Add support for content fields
var clients_generic_form_builder = {
  initialize_fields: function (field, options, val) {
    this.custom_field_options = options;
    this.parent_div_class = options.parent_div_class || "";
    this.label_class = options.label_class || "";
    this.label_parent_class = options.label_parent_class || "control-label";
    this.element_class = options.element_class || "";
    this.element_parent_class =
      options.element_parent_class || "control-element";
    this.child_dropdown_class =
      options.child_dropdown_class || "child_dropdown";
    this.container = jQuery(options.container) || jQuery("body");
    this.options_wrapper = options.options_wrapper || false;
    this.drag_drop_field = options.drag_drop_field || false;
    this.replace_container = options.replace_container || false;
    this.disabled = !options.enabled || false;
    this.ignore_required = options.ignore_required || false;
    this.placeholder = field.placeholder ? unescapeHtml(field.placeholder) : "";
    this.selected_choice = options.selected_choice || false;
    this.parent_field = options.parent_field || "";
    this.return_element = options.return_element || false;
    this.level = options.level || 1;
    this.main_element_type = options.main_element_type || "div";
    this.dropdown_blank = options.dropdown_blank || false;
    this.send_autocomplete_call = options.send_autocomplete_call || false;
    this.name = field.name;
    value_mapping = val;
    this.id_value_mapping = options.id_value_mapping || false;
    field_value = this.id_value_mapping
      ? value_mapping[field.id] || ""
      : value_mapping[this.name] || "";
    this.custom = field.custom;
    this.editable = field.editable === undefined ? true : field.editable;
    this.show_required_star = field.required;
    this.deleteWrapper =
      "<div class='delete_wrapper options-wrapper tooltip delete-field options' title=" +
      I18n.t("js_translations.delete") +
      " ><i class='icon-trash'></i></div>";

    this.element_id = field.id || "";
    if (options.preview) {
      this.element_id += "_preview";
    }

    if (this.required) {
      this.element_class += " required ";
    }
  },

  init_cf: function (feed_json, field_type_list, options, val) {
    this.initialize_fields(feed_json, options, val);
    this.field_type_list = field_type_list;
    var construct_input_options = {
      custom_text: { class_name: "text", input_type: "text" },
      custom_paragraph: { class_name: "paragraph", input_type: "textarea" },
      custom_checkbox: { class_name: "checkbox", input_type: "checkbox" },
      custom_phone_number: { class_name: "phone_number", input_type: "number" },
      custom_date: { class_name: "date", input_type: "date" },
      custom_number: { class_name: "number", input_type: "number" },
      custom_url: { class_name: "url", input_type: "url" },
      custom_decimal: { class_name: "decimal", input_type: "number" },
      custom_static_rich_text: {
        class_name: "static_rich_text reset-colors-in-dark-theme",
        input_type: "static_rich_text",
      },
    };
    var field_type = field_type_list[feed_json.type];
    switch (field_type) {
      case "custom_dropdown":
        this.construct_dropdown_field(feed_json);
        break;
      // Todo: recheck this after email domain stuff
      case "custom_auto_complete":
        if (options.send_autocomplete_call)
          this.construct_auto_complete(feed_json);
        else this.construct_dropdown_field(feed_json);
        break;
      // ToDo: Add support for content fields
      case "custom_static_rich_text":
        break;
      default: // custom_text, custom_email, custom_paragraph, custom_big_number, custom_decimal, custom_checkbox
        this.construct_input_field(
          feed_json,
          construct_input_options[field_type]
        );
        break;
    }
    if (this.return_element) return parent_div;
  },
  set_parent_div: function () {
    if (this.replace_container) {
      jQuery(this.container).empty();
      parent_div = jQuery(this.container);
    } else {
      parent_div = jQuery("<" + this.main_element_type + " />");
    }
    var parentDivClass = this.editable ? "custom-field" : "default-field";
    parent_div.addClass(this.parent_div_class).addClass(parentDivClass);
  },
  construct_label: function (feed_json) {
    label_ele = jQuery("<label />")
      .addClass(this.label_class)
      .text(
        ItilUtil.unEscapeSpecialChars(
          feed_json.name === "email"
            ? I18n.t("js_translations.secondary_emails")
            : feed_json.label
        )
      );
    label_ele.attr("for", feed_json.id);
    if (this.show_required_star) {
      label_ele.append("<sup class='required_star'>*</sup>");
    }
    label_parent = jQuery("<div />").addClass(this.label_parent_class);
  },
  add_drag_information: function (feed_json) {
    if (this.drag_drop_field) {
      new_json = jQuery.extend(true, {}, feed_json);
      parent_div.data("raw", new_json);
      parent_div.data(
        "drag_info",
        ItilUtil.unEscapeSpecialChars(feed_json.label)
      );
    }
  },
  set_element_id: function (element) {
    if (this.element_id) {
      element.attr("id", this.element_id);
    }
  },
  construct_input_field: function (feed_json, construct_options) {
    class_name = construct_options.class_name;
    input_type = construct_options.input_type;
    this.parent_div_class += " " + class_name;
    this.set_parent_div();
    this.construct_label(feed_json);

    var element = null;
    var isDefault = feed_json && feed_json.default;
    switch (input_type) {
      case "textarea":
        element = jQuery("<textarea autocomplete='off'/>");
        rows = 5;
        element.attr("rows", rows);
        break;
      case "checkbox":
        element = jQuery("<input type='checkbox'/>");
        break;
      case "email":
        element = jQuery("<input type='email'autocomplete='off'/>");
        break;
      case "url":
        element = jQuery("<input type='url' autocomplete='off' />").addClass(
          class_name
        );
        break;
      case "number":
        element = jQuery("<input type='number' autocomplete='off' />").addClass(
          class_name
        );
        break;
      default:
        element = jQuery("<input type='text' autocomplete='off'/>").addClass(
          class_name
        );
    }
    this.addTooltip(element);
    element.addClass(this.element_class);

    if (input_type !== "checkbox") {
      element.val(field_value);
      element.attr("placeholder", this.placeholder);
    } else {
      field_value = !!field_value;
      element.prop("checked", field_value); // Use prop for boolean attributes
    }

    element.attr("name", this.name);
    this.set_element_id(element);
    if (this.disabled) {
      element.prop("disabled", true); // Use prop for boolean attributes
    }
    element_parent = jQuery("<div />").addClass(this.element_parent_class);
    element_parent.append(element);
    label_parent.append(label_ele);

    if (input_type !== "checkbox") {
      parent_div.append(label_parent);
      if (this.options_wrapper && this.editable && !isDefault) {
        parent_div.append(this.deleteWrapper);
      }
      parent_div.append(element_parent);
    } else {
      parent_div.append(element_parent);
      parent_div.append(label_parent);
      if (this.options_wrapper && this.editable) {
        parent_div.append(this.deleteWrapper);
      }
    }
    this.add_drag_information(feed_json);
    if (!this.replace_container) parent_div.appendTo(this.container);
  },
  construct_auto_complete: function (feed_json) {
    this.parent_div_class += " autocomplete_dropdown";
    this.set_parent_div();
    this.construct_label(feed_json);
    element = jQuery(
      "<input type='text' autocomplete='off' class='autocomplete_dropdown'/>"
    ).addClass(this.element_class);
    element.attr("placeholder", feed_json.placeholder);
    this.set_element_id(element);
    element.attr("name", this.name);
    element_parent = jQuery("<div />").addClass(this.element_parent_class);
    element_parent.append(element);
    this.addTooltip(element_parent);
    label_parent.append(label_ele);
    parent_div.append(label_parent);
    parent_div.append(element_parent);
    parent_div.appendTo(this.container);
    jQuery(element).val(field_value);
    if (this.disabled) {
      element.prop("disabled", true); // Use prop for boolean attributes
    }
    jQuery(element)
      .data({ url: feed_json.link, placeholder: feed_json.placeholder })
      .select2({
        placeholder: feed_json.placeholder || "",
        minimumInputLength: 2,
        ajax: {
          url: feed_json.link,
          type: "GET",
          data: function (term) {
            return {
              q: term, // search term
            };
          },
          results: function (data) {
            //Response from server should be in the format: {results : [{id: "1", text: "test"},{id: "2", text: "test21"}]}
            return { results: data.results };
          },
        },
      });

    // jQuery(element).select2("val",field_value || "")
    jQuery(parent_div).find(".select2-chosen").text(field_value);
  },

  construct_dropdown_field: function (feed_json, is_autocomplete) {
    // regex_validity = feed_json.regex;
    this.parent_div_class += " dropdown ";
    this.set_parent_div();
    this.construct_label(feed_json);
    var element = jQuery("<select class='select2'/>").addClass(
      this.element_class
    );
    element.attr("name", this.name);
    this.set_element_id(element);
    var choices = feed_json.admin_choices || [];
    var isDefault = feed_json && feed_json.default;

    if (this.dropdown_blank) {
      element.append("<option value=''> ... </option>");
    }
    var choiceVal;
    jQuery.each(choices, function (index, choice) {
      choiceVal = feed_json.editable ? choice.value : choice.name;
      element.append(
        "<option value='" +
          choice.value +
          "' id='" +
          choice.id +
          "'>" +
          choiceVal +
          "</option>"
      );
    });
    if (this.disabled) {
      element.prop("disabled", true); // Use prop for boolean attributes
    }
    if (this.placeholder && !this.dropdown_blank) {
      element.append(
        "<option value='' class='placeholder'>" + this.placeholder + "</option>"
      );
    }
    element_parent = jQuery("<div />").addClass(this.element_parent_class);
    element_parent.append(element);

    label_parent.append(label_ele);
    parent_div.append(label_parent);
    if (this.options_wrapper && this.editable && !isDefault) {
      parent_div.append(this.deleteWrapper);
    }
    parent_div.append(element_parent);
    this.addTooltip(element_parent);
    this.add_drag_information(feed_json);
    if (this.selected_choice) {
      jQuery(this.parent_field).siblings(".dropdown").remove();
      parent_div.addClass("level_" + this.level);
      parent_div.addClass(this.child_dropdown_class);
      parent_div.insertAfter(jQuery(this.parent_field));
    } else if (!this.replace_container) {
      parent_div.appendTo(this.container);
    }

    if (field_value) jQuery(element).val(field_value).trigger("change", true);
  },
  addTooltip: function (element) {
    var showToolTip = jQuery(parent_div).hasClass("default-field");

    if (showToolTip) {
      element.attr({
        title:
          '<div class="req-agent-fields-tooltip"><p class="tooltip-field">' +
          I18n.t(
            "js_translations.conversational_ui.field_can_not_edit_or_delete"
          ) +
          "</p>" +
          "" +
          "</div>",
        "data-html": "true",
      });
      element.addClass("tooltip");
    }
  },
};
