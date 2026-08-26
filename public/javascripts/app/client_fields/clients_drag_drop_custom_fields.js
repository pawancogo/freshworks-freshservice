!(function ($) {
  /**
   * CLASS: GenericCustomFields
   * ===========================
   *
   * On submit of the wrapper form,
   * $('form#SampleCustomFieldsForm').on('submit', function(){
   *    var jsonData = getCustomFieldJson();
   *    formContainer.find("#field_values").val(jsonData.fs_toJSON());
   *    if ($(this).valid()){
   *      $(this).find('#save_btn').attr('disabled', 'disabled');
   *    }
   * });
   */
  window.GenericCustomFields = function (options) {
    this.isForceDisableFields = options.isForceDisableFields;
    this.isAttachCommonEvents = options.isAttachCommonEvents;
    this.custom_fields_type_icon_mapper = {
      text: "sr_text",
      email: "sr_text",
      para: "sr_paragraph",
      number: "sr_numbers",
      dropdown: "sr_dropdown",
      dropdown_blank: "sr_dropdown",
      auto_complete: "sr_dropdown",
      checkbox: "sr_checkbox",
      dependent: "sr_nested_fields",
      decimal: "sr_decimal",
      date: "sr_calendar",
      date_time: "sr_calendar",
      date_only: "sr_calendar",
      big_number: "sr_numbers",
      paragraph: "sr_paragraph",
      url: "sr_url",
      lookup_bigint: "sr_dropdown",
      static_rich_text: "sr_content",
      multi_select_dropdown: "sr_multi_select_dropdown",
      multi_lookup: "sr_multi_select_dropdown",
      attachment: "sr_attachment",
    };

    /* Containers */
    this.formContainer = options.formContainer;
    this.dialogContainer =
      options.dialogContainer;
    this.displayContainer = options.displayContainer;
    this.displayContainerSelector = options.displayContainerSelector;
    this.propertiesContainer =
      options.propertiesContainer;

    this.customFieldOptions = options.custom_field_options;
    this.fieldTemplate = options.fieldTemplate;

    /* Constants */
    this.customFieldTypeMap = options.custom_field_type_map;
    this.customFieldTypeMapInverse = options.custom_field_type_map_inverse;

    /* Optional callback to be called after checkFieldCount() */
    this.checkFieldCountCallBack = options.checkFieldCountCallBack;

    this.custom_fields_container_class =
      options.custom_fields_container_class || "";

    /* This callback will be called during sorting in the stop callback to show any confirm modal etc.. */
    this.sortingConfirmModalCallback = options.sortingConfirmModal;

    /* Dialog elements config */
    this.dialogDOMMap = {
      field_type: this.dialogContainer.find('input[name|="customtype"]'),
      label: this.dialogContainer.find('input[name|="customlabel"]'),
      required_for_agent: this.dialogContainer.find(
        'input[name |= "agentrequired"]'
      ),
      choices: this.dialogContainer.find('div[name|="customchoices"]'),
    };

    this.strings = {
      untitled: I18n.t("js_translations.custom_fields.untitled"),
      first_choice: I18n.t("js_translations.custom_fields.first_choice"),
      no_choice_message: I18n.t(
        "js_translations.custom_fields.no_choice_message"
      ),
      confirm_delete: I18n.t("js_translations.custom_fields.confirm_delete"),
      move_here: I18n.t("js_translations.custom_fields.move_here"),
    };

    this.nestedFieldCheck = null;
    this.dialogHidden = true;
    this.SourceField = null;

    this.eventNamespace = "ITIL_DRAG_DROP_CUSTOM_FIELDS";
    this.fieldsMaxCount = options.fieldsMaxCount;
    this.show_field_limit = options.show_field_limit;
  };

  GenericCustomFields.prototype = {
    // To be called explicitly on the class instance, to get started
    init: function (detachPropertiesPopupEvents) {
      var self = this;
      // event namespacing
      var events = [
        "click",
        "focusin",
        "change",
        "blur",
        "hover",
        "submit",
        "mouseup",
        "mousedown",
      ];
      var nsEvent = function (e) {
        return e + "." + self.eventNamespace;
      };
      this.nsEvents = {};
      events.forEach(function (e) {
        self.nsEvents[e] = nsEvent(e);
      });

      this.detachEvents(detachPropertiesPopupEvents);
      if(this.isAttachCommonEvents){
        this.addValidators();
        this.addDocumentEvents();
      }
      this.attachEvents();
      this.prepareDragDrop();
      this.checkFieldCount();
    },

    addValidators: function () {
      this.addCustomJqueryValidators();
      this.addSubmitValidator();
    },

    addCustomJqueryValidators: function () {
      // Todo: custom validators for nested and content fields?
    },

    isCorrectDisplayContainerEvent: function () {
      return (
        this.propertiesContainer.data("field-container-id") ===
        this.displayContainerSelector
      );
    },

    addDocumentEvents: function () {
      var self = this;
      $(document).on("keyup", function (e) {
        if (e.keyCode === ItilUtil.KEYS.ESC) {
          self.dialogContainer
            .find("#cancel-button")
            .trigger(self.nsEvents.click);
        }
      });

      $(document).on(this.nsEvents.mouseup, function () {
        self.formContainer
          .find("#custom_fields > div")
          .removeClass("is_dragged");
      });
    },

    resetSubsections: function () {
      if (!this.SourceField || !this.SourceField.data('raw')) {
        return;
      }

      var field_type = this.customFieldTypeMap[this.SourceField.data('raw').type];
      if (!field_type) {
        return;
      }
      var removeBulkChoiceBtn = jQuery('#removebulkchoice');
      // For a dropdown, close the bulk choice section if it is open
      if (field_type === 'custom_dropdown' && removeBulkChoiceBtn.length && !removeBulkChoiceBtn.hasClass('hide')) {
        removeBulkChoiceBtn.trigger('click');
      }
    },

    addSubmitValidator: function () {
      var self = this;
      this.propertiesContainer.validate(this.propertiesFormValidatorRules());
      this.propertiesContainer.on(this.nsEvents.submit, function () {
        if (self.isCorrectDisplayContainerEvent() && jQuery(this).valid()) {
          self.resetSubsections();
          var duplicateValues = self.findDuplicateChoices();
          if (duplicateValues.length) {
            self.dialogContainer
              .find("#dropdown-choice-duplicate")
              .text(I18n.t("js_translations.catalog.items.duplicate_choices"))
              .show();
            self.dialogContainer.find(".dropchoice input").each(function () {
              if (duplicateValues.indexOf(this.value) >= 0)
                $(this).addClass("duplicate-value-indicator");
            });
            return false;
          }
          self.saveDataObj();
          self.hideDialog();
          self.displayContainer.find("li:last").data("fresh", null); //removing fresh attribute for fields created using button click and not by dragging
        }
        return false;
      });
    },

    propertiesFormValidatorRules: function () {
      var self = this;
      return {
        rules: {
          choicelist: {
            required: {
              depends: function (element) {
                self.dialogContainer.find("#ChoiceListValidation").val("");
                if (
                  self.dialogContainer.find("#DropFieldChoices:visible").length
                ) {
                  choiceValues = "";
                  // 'allow-empty-choices' : allow dropdown to save with empty choices, whose value will be filled later while actual rendering.
                  $.each(
                    self.dialogContainer
                      .find("#DropFieldChoices")
                      .find("input"),
                    function (index, item) {
                      if ($(item).not("#bulk_add_button").length) {
                        choiceValues += $(item).data("allow_empty_choices")
                          ? true
                          : item.value;
                      }
                    }
                  );
                  return $.trim(choiceValues) === "";
                } else {
                  return false;
                }
              },
            },
          },
          customlabel: {
            required: {
              depends: function (element) {
                return (
                  self.dialogContainer.find("#FieldLabels").css("display") !=
                  "none"
                );
              },
            },
          },
        },
        messages: {},
        onkeyup: false,
        onclick: false,
      };
    },

    /*
               This method detaches all the events that are attached.
               The flag 'detachPropertiesPopupEvents' is passed from the init() method in the instance.
               If 'detachPropertiesPopupEvents' is true, it means this is the first instance and events attached to the properties popup should be detached.
               We won't pass this flag from any other place the detachEvents method was called.
           */
    detachEvents: function (detachPropertiesPopupEvents) {
      // todo: nested stuff
      this.dialogContainer.off(
        this.nsEvents.click,
        "#addbulkchoice, #removebulkchoice"
      );
      this.dialogContainer
        .find(".ficon-close1, #cancel-button")
        .off(this.nsEvents.click);

      this.formContainer
        .find(".accordion")
        .off(this.nsEvents.click, "li .delete-field");
      this.formContainer.find("#custom_fields").off(this.nsEvents.click);
      this.formContainer
        .find("#custom_fields")
        .off(this.nsEvents.mousedown + " " + this.nsEvents.mouseup);

      $(document).off(this.nsEvents.mouseup);

      if (detachPropertiesPopupEvents) {
        this.detachEventsAtttachedForFieldProperties();
      }

      this.isFormModified = false;
      localStorage.removeItem("isFormModified");
    },

    /* The events mentioned in this function are attached for each field group,
               so multiple event will be attached to same element based on number of field group,
               So we will be detaching all the events attached to field groups
           */
    detachEventsAtttachedForFieldProperties: function () {
      this.displayContainer.off(this.nsEvents.click, "li");
      this.dialogContainer.find("input").off(this.nsEvents.change);
      this.formContainer.find(".accordion").off(this.nsEvents.click);
      this.dialogContainer.find("#DropFieldChoices").off(this.nsEvents.click);
      this.dialogContainer.off(this.nsEvents.click, "#addchoice");
      this.propertiesContainer.off(this.nsEvents.submit);
    },
    dropAddChoices: function (choice, field) {
      var self = this;
      var add_choice = jQuery(field);
      var inputEle = DOMPurify.sanitize(
        choice || jQuery("#addchoice").siblings("input").val()
      );
      var filteredChoices = self.getChoiceValues();
      if (filteredChoices.indexOf(inputEle) < 0) {
        self.dialogContainer.find("#dropdown-choice-duplicate").hide();
        self.addChoiceinDialog(
          {
            value: DOMPurify.sanitize(inputEle),
            id: Math.floor(Math.random() * 10000000),
            position: 1,
          },
          true
        );
        add_choice.siblings("input").val("");
        self.saveAllChoices();
      } else {
        self.dialogContainer
          .find("#dropdown-choice-duplicate")
          .text(I18n.t("js_translations.catalog.items.duplicate_choice"))
          .show();
      }
    },

    attachEvents: function () {
      var self = this;

      this.dialogContainer
        .find("#DropFieldChoices")
        .on(this.nsEvents.click, ".deleteChoice", function () {
          if (
            self.isCorrectDisplayContainerEvent() &&
            $(this).parents("fieldset").siblings(":visible").length !== 0
          ) {
            $(this).parents("fieldset").hide();
            self.saveAllChoices();
          }
        });
      this.dialogContainer.on(this.nsEvents.click, "#addchoice", function (e) {
        if (self.isCorrectDisplayContainerEvent()) {
          e.stopImmediatePropagation(); // This will skip all other events attached to it
          self.dropAddChoices(false, this);
        }
      });

      this.dialogContainer.on(
        this.nsEvents.click,
        ".ficon-close1, #cancel-button",
        function (e) {
          if (self.isCorrectDisplayContainerEvent()) {
            // on click of close, reset the bulk choice dialog if it was open
            self.resetSubsections();
            if ($(self.SourceField).data("fresh")) {
              $(self.SourceField).remove();
              self.SourceField = null;
            }
            self.hideDialog();
            self.checkBoxReset();
          }
        }
      );

      this.propertiesContainer.on(this.nsEvents.submit, function (event) {
        if ($(document.activeElement).attr("id") === "add_text") {
          event.preventDefault();
          $("#addchoice").trigger("click");
        }
      });

      this.dialogContainer.on(
        this.nsEvents.click,
        "#addbulkchoice, #removebulkchoice",
        function (e) {
          e.preventDefault();
          var user_type = $(this).attr("user-type");
          $(".drop_" + user_type).toggleClass("hide");
          $("." + user_type + " #addbulkchoice").toggleClass("hide");
          $("." + user_type + " #removebulkchoice").toggleClass("hide");
          $(".bulk_" + user_type).toggleClass("hide");
          $("." + user_type + " .bulk-sub-content").toggleClass("hide");
          if ($(this).attr("id") === "addbulkchoice") {
            var bulk_add_textarea = $(".bulk_" + user_type).find(
              "textarea#bulk-add"
            );
            bulk_add_textarea.focus();
            if (!bulk_add_textarea.next().hasClass("hide")) {
              bulk_add_textarea.next().addClass("hide");
            }
          }
        }
      );

      this.dialogContainer.on(
        this.nsEvents.click,
        "#bulk_add_button",
        function (e) {
          if (!self.isCorrectDisplayContainerEvent()) {
            return false;
          }
          if ($(this).parent().hasClass("hide")) {
            return;
          }
          e.preventDefault();
          e.stopImmediatePropagation();
          var user_type = $(this).parent().attr("user-type");
          var target = jQuery(this).parent().find("textarea#bulk-add");
          var choices = target.val().split("\n");
          if (choices.length) {
            var cachedChoices = $(self.SourceField).data("raw").choices;
            var filteredChoices = self.getChoiceValues(cachedChoices);
            choices.uniq().each(function (choice) {
              if (filteredChoices.indexOf(choice) < 0) {
                self.addChoiceinDialog(
                  {
                    value: DOMPurify.sanitize(choice),
                    id: Math.floor(Math.random() * 10000000),
                    position: 1,
                  },
                  true
                );
              }
            });
          }
          target.val("");
          $("." + user_type + " #removebulkchoice").trigger("click");
          choices.length && self.saveAllChoices();
        }
      );

      this.dialogContainer.find("textarea#bulk-add").on(
        "paste, input",
        _.debounce(function (e) {
          var choices_count = $(this).val().split("\n").length,
            count_info_elm = $(this).next();
          if (choices_count > 5000) {
            count_info_elm.removeClass("hide");
          } else if (!count_info_elm.hasClass("hide")) {
            count_info_elm.addClass("hide");
          }
        }, 200)
      );

      this.displayContainer.on(this.nsEvents.click, "li", function (e) {
        if (jQuery(e.target).hasClass("icon-info")) {
          return false;
        }
        self.showFieldDialog($(this));
      });

      jQuery(".ui-custom-form li").on(
        this.nsEvents.hover,
        function () {
          jQuery(this).addClass("hover");
        },
        function () {
          jQuery(this).removeClass("hover");
        }
      );

      this.dialogContainer.find("input").on(this.nsEvents.change, function (e) {
        if (!self.isCorrectDisplayContainerEvent()) {
          return false;
        }
        e.stopImmediatePropagation();
        var sourceData = $.extend(true, {}, $(self.SourceField).data("raw"));
        switch (this.name) {
          case "choice":
            sourceData.choices = self.getAllChoices(self.dialogDOMMap.choices);
            break;
        }
        self.setAction(sourceData, "update");
      });

      this.formContainer.find(".accordion").last().children("li").show();
      this.formContainer.find(".accordion").last().prev().children().html("-");

      this.formContainer
        .find(".accordion")
        .on(this.nsEvents.click, "li .delete-field", function (event) {
          event.stopPropagation();
          var parentLI = $(this).parents("li.custom-field");
          ItilUtil.showFDPrompt(jQuery("#delete_confirm"));
          self.deleteField(parentLI);
        });

      this.formContainer
        .find("#custom_fields")
        .on(this.nsEvents.click, "li", function () {
          var target = $(this);
          self.displayContainer
            .closest("li.fg-container")
            .removeClass("collapsed");
          if (
            !target.hasClass("ui-sortable-helper") &&
            !target.parent().hasClass("sort-started")
          ) {
            // to ignore if its being dragged
            var type = target.data("type");
            var field_type = target.data("fieldType");
            jQuery("#fg-fields-container-clients-1").append("<li></li>");
            if (type) {
              jQuery("#fg-fields-container-clients-1")
                .find("li:last")
                .data("fresh", true);
              var newOptions = $.extend(true, {}, self.customFieldOptions);
              newOptions.container = "#fg-fields-container-clients-1 > li:last";
              newOptions.return_element = true;
              newOptions.replace_container = true;
              var appendElement = clients_generic_form_builder.init_cf(
                self.getFreshField(type, field_type, 1),
                self.customFieldTypeMap,
                newOptions,
                ""
              );
              appendElement.data("fresh", true);
              self.showFieldDialog(appendElement);
              self.formContainer.trigger("newField", appendElement);
            }
          }
        });

      this.formContainer
        .find("#custom_fields")
        .on(
          this.nsEvents.mousedown + " " + this.nsEvents.mouseup,
          "> div",
          function () {
            $(this).addClass("is_dragged");
          }
        );
    },

    // Skip this method for non sortab;e group
    prepareDragDrop: function () {
      var self = this;
      var $sortable = this.displayContainer;
      var $draggable = this.formContainer.find("#custom_fields li");

      // Don't make the fields sortable if it was unsortable fields container
      if (
        $sortable.closest("li.fg-container").data("fg-info").unsortableFields
      ) {
        // Make the sortable container droppable to show the error message when we try to add a new field inside field group
        $sortable.droppable({
          drop: function (event, ui) {
            ItilUtil.showToastr(
              I18n.t(
                "js_translations.client_fields.can_not_add_fields_to_non_client"
              ),
              "error"
            );
          },
        });
        return;
      }

      $draggable.draggable({
        connectToSortable:
          this.custom_fields_container_class + ":not(.unsortable)",
        helper: "clone",
        stack: "form#updateform_clients #custom_fields li", // Hard coding the selector, .selector property is removed in jQuery 3.7
        revert: "invalid",
        appendTo: "form#updateform_clients", // Hard coding the selector, .selector property is removed in jQuery 3.7
        zIndex: 10000,
        stop: function (event, ui) {
          // When the draggable field like text or other field is dropped in undropable area, remove the tooltip which was not removed automatically
          var $visibleTooltip = jQuery(".twipsy.in");
          if ($visibleTooltip.length) $visibleTooltip.removeClass("in").hide();
        },
      });

      $sortable
        .smoothSort({
          revert: true,
          items: "li:not(.freshid-field)",
          scroll: true,
          connectWith: this.custom_fields_container_class,
          start: function (ev, ui) {
            var eleText = ui.item.data("drag_info");
            $("body").addClass("disabled_popover");
            setTimeout(function () {
              $(".twipsy.fade").removeClass("in").hide();
            }, 500);
            if (eleText === null || eleText === "") {
              eleText = self.strings.move_here;
            }
            var ph = self.displayContainer.find(".ui-sortable-placeholder");
            ph.addClass("parent-drag formServeSortPlaceholder");
            ph.html(
              '<div class="ui-dragging-text">' +
                (eleText.length > 23 ? eleText.substr(0, 21) + ".." : eleText) +
                "</div>"
            );
            if (!self.dialogHidden) {
              self.SourceField.data("fresh") === true
                ? jQuery("#Commitfieldtype").trigger("click")
                : jQuery("#cancel-button").trigger("click");
            }
            self.isFormModified = localStorage.setItem("isFormModified", true);
          },
          receive: function () {
            self.checkFieldCount();
          },
          stop: function (ev, ui) {
            $("body").removeClass("disabled_popover");
            if (ui.item.data("fresh")) {
              type = ui.item.data("type");
              field_type = ui.item.data("fieldType");
              if (type) {
                var newOptions = $.extend(true, {}, self.customFieldOptions);
                newOptions.container = ui.item;
                newOptions.return_element = true;
                newOptions.replace_container = true;
                var created = clients_generic_form_builder.init_cf(
                  self.getFreshField(type, field_type, 1),
                  self.customFieldTypeMap,
                  newOptions,
                  ""
                );
                self.showFieldDialog(created);
                self.formContainer.trigger("newField", created);
              }
            } else {
              // simple fields sort action
              setTimeout(function () {
                self.checkFieldCount();
              });
              self.sortingConfirmModalCallback &&
                self.sortingConfirmModalCallback(ui, $sortable, self);
            }
          },
        })
        .droppable();

      var OP1 = 0,
        ddTop = 0,
        ddHeight = 0,
        ddSHeight = 0;

      this.dialogContainer.find(".customchoices").sortable({
        items: "fieldset",
        handle: ".ficon-reorder1",
        scroll: true,
        tolerance: "pointer",
        sort: function (event, ui) {
          var $customChoices = self.dialogContainer.find(".customchoices");
          ddTop = $customChoices.scrollTop();
          ddHeight = $customChoices.height();
          ddSHeight = $customChoices[0].scrollHeight;
          if (OP1 < ui.position.top && ddSHeight >= ddTop + ddHeight)
            $(".customchoices").scrollTop(ddTop + 2);
          else if (OP1 > ui.position.top && ddTop > 0)
            $(".customchoices").scrollTop(ddTop - 2);
          OP1 = ui.position.top;
        },
        stop: function (ev) {
          self.saveAllChoices();
        },
      });
    },

    getCustomFieldJson: function (nextPosition, $formContainer, fieldsToSkip) {
      var allfields = $A();
      var _self = this;
      // delete fields which is not required to send to post call
      var deleteFields = [
        "dom_type",
        "levels",
        "visible",
        "required_for_closure",
        "admin_choices",
        "type_as_token",
        "agent_default_field",
        "custom_dom_type",
        "fields",
      ];
      $formContainer.find("li").each(function (index, domLi) {
        var data = $(domLi).data("raw");
        if (fieldsToSkip.includes(data.name)) return;
        if (typeof data != "undefined") {
          _self.setAction(data, "update");
          deleteFields.forEach(function (key) {
            delete data[key];
          });
          data.position = nextPosition + 1;
          data.user_field_group_id = $formContainer
            .closest("li.fg-container")
            .data("fg-info").id;
          allfields.push(data);
          nextPosition++;
        }
      });
      return allfields;
    },

    getFreshField: function (type, field_type, level) {
      if (level > 3) return;
      var freshField = $.extend(true, {}, this.fieldTemplate, {});
      freshField.field_type = field_type;
      freshField.type = this.customFieldTypeMapInverse[field_type];
      freshField.fields = [];
      // todo: need to revist
      if (type === "dropdown") {
        freshField.choices = [
          {
            value: this.strings.first_choice,
            id: Math.floor(Math.random() * 10000000),
            position: 1,
          },
        ];
      }
      return freshField;
    },

    addChoiceinDialog: function (data, prepend, dom) {
      dom = dom || this.dialogDOMMap.choices;
      data = data || {
        value: "",
        id: Math.floor(Math.random() * 10000000),
        position: 1,
      };
      prepend = prepend;
      var $element = $(
        "<input class= 'client_text' type='text' autocomplete='off'/>"
      );
      var $wrapper = $("<div class='dd_choice_field'></div>");
      var inputData = $element
        .val(unescapeHtml(data.value))
        .attr("data_id", data.id)
        .attr("data_position", data.position)
        .change(function () {
          $("#ChoiceListValidation").next("label").hide();
          $("input.duplicate-value-indicator").removeClass(
            "duplicate-value-indicator"
          );
          $("#dropdown-choice-duplicate").hide();
        });
      var dropSpan = $("<span class='dropchoice' />")
        .append("<span class='ficon-reorder1' />")
        .append(inputData)
        .append(
          '<i class="rounded-minus-icon user-icon delete deleteChoice"></i>'
        );
      $wrapper.append(dropSpan);
      var _field = $("<fieldset />").append($wrapper);
      if (typeof (data._destroy) != "undefined") {
      	_field.addClass("hide");
      }
      prepend ? _field.prependTo(dom) : _field.appendTo(dom);
      $element.focus();
    },

    getAllChoices: function (dom) {
      var choices = $A();
      var sourceFieldData = $(this.SourceField).data("raw");
      dom.find("fieldset").each(function (choiceset) {
        var temp = {
            value: "",
            id: "",
          },
          inputBox = $(this).find("span.dropchoice input");
        temp.value = escapeHtml(inputBox.val());
        if (inputBox.attr("data_id")) {
          temp.id = inputBox.attr("data_id");
        }
        if (!jQuery(this).is(":visible")) {
          temp._destroy = true;
          temp.field_id = sourceFieldData.id;
        }
        temp.position = choiceset + 1;
        
        var currentChoice = _.find(sourceFieldData.choices, function(choice) { return choice.id === temp.id});
        if(currentChoice) {
          temp.dependent_ids = currentChoice.dependent_ids;
        }
        if (jQuery.trim(temp.value) !== "") {
          choices.push(temp);
        }
      });
      return choices;
    },

    saveAllChoices: function () {
      var sourceData = $.extend(true, {}, $(this.SourceField).data("raw"));
      sourceData.choices = this.getAllChoices(this.dialogDOMMap.choices);
      sourceData.custom_field_choices_attributes = sourceData.choices;
      this.setAction(sourceData, "update");
      var newOptions = $.extend(true, {}, this.customFieldOptions);
      newOptions.container = this.SourceField;
      newOptions.replace_container = true;
      clients_generic_form_builder.init_cf(
        sourceData,
        this.customFieldTypeMap,
        newOptions,
        ""
      );
    },

    setAction: function (obj, action) {
      obj.action = obj.id
        ? obj.action != "delete"
          ? "update"
          : "delete"
        : "create";
    },

    hideDialog: function () {
      jQuery("#scroll-to-top").show();
      var self = this;
      self.checkFieldCount();
      // if the popup appears at the bottom it takes unwanted white space at the bottom after hidden, so setting the top to 0
      self.dialogContainer.css({
        display: "none",
        top: 0,
      });
      self.dialogHidden = true;
      self.dialogContainer.find("#field-icon").attr("class", "solid_icon");
      self.dialogContainer.find("#default-label").addClass("hide");
      self.dialogContainer.find("#nestedTextarea").prop("rows", 6);
      self.displayContainer.find("li").removeClass("active");
      if (self.dialogContainer.find("#customlabel-error").length) {
        self.dialogContainer.find("#customlabel-error").hide();
      }
      if (self.dialogContainer.find('input[name|="customlabel"]').hasClass("error")) {
        self.dialogContainer
          .find('input[name|="customlabel"]')
          .removeClass("error");
      }
      $('.modal-backdrop').remove();
    },
    checkFieldCount: function (displayContainer) {
      var $displayContainer = displayContainer || this.displayContainer;
      if ($displayContainer.parent().find(".empty-field-group").length === 0) {
        $displayContainer.after(
          HBSUtils.getTemplate("user_fields/empty_fields")
        );
      }
      var isDisplayContainerHasField =
        $displayContainer.find("> li").filter(function (index, li) {
          return jQuery(li).css("display") != "none";
        }).length > 0;
      isDisplayContainerHasField
        ? $displayContainer.addClass("stuffed")
        : $displayContainer.removeClass("stuffed");
      this.checkFieldCountCallBack &&
        this.checkFieldCountCallBack($displayContainer);
    },

    showFieldDialog: function (element) {
      var self = this;
      jQuery("#scroll-to-top").hide();
      element[0].scrollIntoView({ behavior: 'smooth', block: 'center' });
      if (!this.dialogHidden) {
        jQuery("#cancel-button").trigger("click");
      }
      jQuery(this.custom_fields_container_class)
        .find(">li")
        .removeClass("active");
      jQuery(element).addClass("active");
      this.dialogOnLoad(element);
      var offset = $(element).offset();
      offset.left += $(element).width();
      offset.top -= 50;
      var animateObject;
      this.dialogContainer.css("right", 0);
      this.dialogContainer.css("left", "inherit");
      animateObject = { right: 0 };
      this.dialogContainer.show();
      this.dialogContainer.animate(animateObject, {
        duration: "slow",
        easing: "easeOutExpo",
      });
      setTimeout(function () {
        self.dialogContainer
        .find("#FieldLabels input:first")
        .trigger("focus")
        .select();
      }, 500);
      this.dialogHidden = false;

      // Used to find which field group container dialog was open
      this.propertiesContainer.data(
        "field-container-id",
        this.displayContainerSelector
      );
    },

    deleteField: function (sourcefield) {
      var self = this;
      $("#confirmModal [data-submit]")
        .off("click")
        .on(
          "click",
          {
            sourcefield: $(sourcefield),
            displayContainer: $(sourcefield).closest("ul.accordion"),
          },
          function (event) {
            sourcefield = event.data.sourcefield;
            var sourceData = sourcefield.data("raw");
            if (sourceData.id === "" || sourceData.id === null) {
              sourcefield.remove();
            } else {
              sourceData.action = "delete";
              sourceData.deleted = true;
              sourcefield.hide();
            }
            self.checkFieldCount(event.data.displayContainer);
            $(self.formContainer).trigger("fieldDeleted", sourcefield);
            self.isFormModified = localStorage.setItem("isFormModified", true);
          }
        );
    },

    dialogOnLoad: function (sourceField) {
      var self = this;
      // Dialog Population Method
      this.checkFieldCount();
      this.checkBoxReset();
      try {
        this.propertiesContainer.find(":input").each(function () {
          switch (this.type) {
            case "text":
            case "textarea":
              $(this).val("");
              break;
          }
        });

        this.dialogContainer.find("#ChoiceListValidation").next("label").hide();
        this.SourceField = sourceField;

        sourceDomMap = {
          label: $(sourceField).find("label"),
        };
        var sourceData = $.extend(true, {}, $(sourceField).data("raw"));
        sourceData.editable = typeof sourceData.editable !== 'undefined' ? sourceData.editable : !sourceData.default;
        var field_type = self.getFieldType(sourceData);

        if(this.show_field_limit) {

          if(!sourceData.default) {
            var textToShow = I18n.t('js_translations.fields_left', {'count': this.fieldsMaxCount[field_type]});
            this.dialogContainer.find(".field-count-info").show();
            this.dialogContainer.find(".field-count-info").text(textToShow);
          }
          else {
            this.dialogContainer.find(".field-count-info").text('').hide();
          }

        }

        var fieldTypeForIcon = sourceData.field_type
          ? sourceData.field_type.slice("custom_".length)
          : sourceData.dom_type;
        var iconClass =
          "ficon-" + this.custom_fields_type_icon_mapper[fieldTypeForIcon];
        this.dialogContainer.find("#field-icon").addClass(iconClass);
        this.dialogContainer
          .find("#field-name")
          .text(sourceData.label || I18n.t("js_translations.client_fields.new_field"));
        if (sourceData.default) {
          this.dialogContainer.find("#default-label").removeClass("hide");
        } else {
          this.dialogContainer.find("#default-label").addClass("hide");
        }

        this.nestedFieldCheck =
          (field_type === "custom_dropdown" ||
            field_type === "custom_auto_complete") &&
          sourceData.field_options.dependent != undefined &&
          sourceData.field_options.dependent === "true";

        this.dialogDOMMap.field_type.val(field_type);

        var label = ItilUtil.unEscapeSpecialChars(
          sourceData.label || this.strings.untitled
        );
        this.dialogDOMMap.label.val(label);

        var label_fields = [this.dialogDOMMap.label];
        var isEditable = sourceData.editable;
        label_fields.each(function (field) {
          isEditable
            ? field
                .removeAttr("disabled")
                .parent("label")
                .removeClass("disabled")
            : field
                .attr("disabled", "true")
                .parent("label")
                .addClass("disabled");
        });
        //Hiding and disabling fresh-id fields in popup for v2 account
        $('body').addClass("client-field-side-modal-open").append("<div class='modal-backdrop fade in'></div>");
        var fType = sourceData.field_type;
        var fName = sourceData.name;
        var nonEditableFields = ["name", "state"];
        var isAllPropsNonEditable =
          nonEditableFields.includes(fName) || this.isForceDisableFields;
        var showChoices = isEditable;

        if (
          isAllPropsNonEditable &&
          (!isEditable || this.isForceDisableFields)
        ) {
          var fields = [this.dialogDOMMap.required_for_agent];
          fields.each(function (field) {
            field.attr("disabled", "true").parent("label").addClass("disabled");
          });
        }

        this.dialogDOMMap.choices.empty();

        if (this.nestedFieldCheck) {
          // ToDo: for nested field use CustoNestedFields
        } else {
          var choices = sourceData.choices || [];
          choices.each(function (item) {
            self.addChoiceinDialog(item, false, self.dialogDOMMap.choices);
          });
        }

        this.dialogContainer
          .find("#FieldLabels")
          .toggle(!this.nestedFieldCheck);

        this.dialogDOMMap.required_for_agent.attr(
          "checked",
          sourceData.required
        );

        this.dialogContainer
          .find("#DropFieldChoices, #dropdown-choice-duplicate")
          .hide();

        if (
          (field_type === "custom_dropdown" ||
            field_type === "custom_auto_complete") &&
          !this.nestedFieldCheck &&
          showChoices
        ) {
          var $dropChoices = this.dialogContainer.find("#DropFieldChoices");
          $dropChoices.find("#addchoice").show(); // show add option button
          $dropChoices.show(); // show dropdown section

          // Updating the data-attribute to skip empty-choices validation while saving the dropdown
          if (sourceData.field_options.allow_empty_choices === "true") {
            $dropChoices
              .find("#ChoiceListValidation")
              .data("allow_empty_choices", "true");
          } else {
            $dropChoices
              .find("#ChoiceListValidation")
              .data("allow_empty_choices", null)
              .removeData("allow_empty_choices");
          }
          var $dropdownText = $dropChoices.find("input[type='text']");
          var $dropdownEdits = $dropChoices.find(
            ".addchoice, .deleteChoice, .ficon-reorder1"
          );
          if (sourceData.editable) {
            $dropdownText.removeAttr("disabled");
            $dropdownEdits.removeClass("disabled").removeAttr("disabled");
          } else {
            $dropdownText.attr("disabled", "true");
            $dropdownEdits.addClass("disabled").attr("disabled", "true");
          }
        }

        this.dialogContainer.find("select").select2("destroy");
      } catch (e) {
        alert(e);
        console.error(e);
      }
    },

    saveDataObj: function () {
      if (this.SourceField !== null) {
        this.isFormModified = localStorage.setItem("isFormModified", true);
        var sourceData = $.extend(
          true,
          {},
          jQuery(this.SourceField).data("raw")
        );

        sourceData.label = this.dialogDOMMap.label.val();

        var $agentReqField =
          this.dialogDOMMap.required_for_agent.prop("checked");
        sourceData.required = $agentReqField;

        this.setAction(sourceData, "update");

        if (this.nestedFieldCheck) {
          // ToDo: implement
        } else {
          var allChoices = this.getAllChoices(this.dialogDOMMap.choices);
          sourceData.choices = allChoices;
          sourceData.custom_field_choices_attributes = allChoices;
        }

        var newOptions = $.extend(true, {}, this.customFieldOptions);
        newOptions.container = this.SourceField;
        newOptions.replace_container = true;
        clients_generic_form_builder.init_cf(
          sourceData,
          this.customFieldTypeMap,
          newOptions,
          ""
        );
        var customEventType = $(this.SourceField).data("fresh")
          ? "fieldAdded"
          : "fieldModified";
        $(this.SourceField).data("fresh", false);
        $(this.formContainer).trigger(customEventType, this.SourceField);
      }
    },

    destroy: function () {
      this.detachEvents();
      this.displayContainer.find(".ui-form li").empty().remove();
    },

    updateOptions: function (options) {
      for (var opt in options)
        if (this[opt] != undefined && typeof this[opt] != "function")
          this[opt] = options[opt];
    },

    isFieldDisabled: function (check_field, change_field) {
      if (jQuery(check_field).is(":checked")) {
        change_field
          .removeAttr("disabled")
          .parent("label")
          .removeClass("disabled");
      } else {
        change_field
          .attr({ checked: false, disabled: "true" })
          .parent("label")
          .addClass("disabled");
      }
    },

    checkBoxReset: function () {
      var fields = [this.dialogDOMMap.required_for_agent];
      fields.each(function (field) {
        field
          .attr("checked", false)
          .removeAttr("disabled")
          .parent("label")
          .removeClass("disabled");
      });
    },

    getChoiceValues: function (cachedChoices) {
      var availChoices =
        cachedChoices || this.getAllChoices(this.dialogDOMMap.choices) || [];
      var choiceList = [];
      availChoices.forEach(function (choice) {
        if (
          choice._destroy === undefined ||
          (cachedChoices && choice._destroy === false)
        )
          choiceList.push(choice.value);
      });
      return choiceList;
    },

    findDuplicateChoices: function () {
      var result = [];
      var choiceList = this.getChoiceValues();
      choiceList.forEach(function (element, index) {
        if (
          choiceList.indexOf(element, index + 1) >= 0 &&
          result.indexOf(element) < 0
        ) {
          result.push(element);
        }
      });
      return result;
    },

    getFieldType: function (field) {
      var field_type = this.customFieldTypeMap[field.type];
      //    if (field.type >= 1000) {
      //        field_type = this.customFieldTypeMap[field.type];
      //    } else {
      //        field_type = field.custom_dom_type;
      //    }
      return field_type;
    },
  };
})(jQuery);
