/**
 * Autofills values of certain defined fields from parent form into matching fields in child form
 *
 * Supported autofill types          : text | paragraph | number | decimal | dropdown | url | datetime
 * Supported autofill trigger events : 'focus-out' for text fields | 'change' for dropdowns | 'change' for date input fields
 *
 * @param options {parentContainerEl, childContainerEl, autoFillTriggerParent, module, afTriggerClasses, afTriggerClassDomTypeMapping, afTriggerElements}
 */
ParentChildAutoFillHelper = function (options) {
  "use strict";

  // Define defaults
  var defaultValues = {
    parentContainerEl: '',
    childContainerEl: '',
    autoFillTriggerParent: '',
    module: '',
    afTriggerClasses: ['text', 'checkbox', 'paragraph', 'number', 'decimal', 'dropdown', 'date', 'url', 'rich_text'],// 'af' implies 'autofilleable'
    afTriggerClassDomTypeMapping: { 'text': 'input', 'checkbox': 'input', 'number': 'input', 'decimal': 'input', 'paragraph': 'textarea', 'dropdown': 'select', 'date': 'input', 'url': 'input', 'rich_text': '[contenteditable="true"]' },
    afTriggerElements: [
      "input[type='text']:not('.search-select')",                        // text | number | decimal
      ".date_time_box > input[type='text']",                             // date field (including date and time)
      "input[type='email']",
      "input[type='url']",                                            // email (seeded field in onboarding case only)
      "textarea",                                                         // paragraph; dropdown - will be handled separately via change event hook
      "[contenteditable='true']"                                                         // rich text
    ],
    canInit: false,
  };

  // Set defaults for input params
  options = $.extend(true, {}, defaultValues, options);                   // Similar to _.defaults(options, defaultValues);

  // Abort if no target elements
  var canInit = options.canInit || $(options.childContainerEl).children().length > 0;
  if (!canInit) { return; }

  // Port each incoming valid props into instance attributes
  Object.keys(options).forEach(function (key) {
    this[key] = options[key];
  }.bind(this));

  // Prepare
  this.parentLabels = this.collectAutoFillableValues();                        // auto-filleable parent labels
  this.hookAutoFillTriggers();
};

ParentChildAutoFillHelper.prototype = {

  // Returns only autofilleable labels (matching autofilleable classes) in the parent container
  collectAutoFillableValues: function () {
    var _parentLabels = [];
    var parentLi = this.parentContainerEl.find(".custom-field").not('.static_rich_text, .custom_attachment');
    var parentListItemsCount = parentLi.length;
    for (var j = 0; j < parentListItemsCount; j++) {
      var $li = $(parentLi[j]);
      var isAutoFillableTrigger = this.afTriggerClasses.some(function (cls) { return $li.hasClass(cls); });
      if (isAutoFillableTrigger) {
        _parentLabels.push($li.find("label:first").text().replace('*', '').trim());
      }
    }
    return _parentLabels;
  },

  // Hooks autofill trigger event for the default ('this.afTriggerElements') trigger elements of the given parent
  hookAutoFillTriggers: function () {
    var self = this;
    var $src = this.autoFillTriggerParent;
    var triggerEls = self.afTriggerElements.join();
    var copyValue = function () {
      var $parent = $(this).hasClass('hasDatePicker') ? $(this).parent().parent() : $(this).parent();
      $parent =  $(this).parents('.rich_text').length > 0 ? $(this).parents('.rich_text').find('.control-element') : $parent;

      var label = $parent.parent().hasClass('checkbox') ? self.trimLabel($parent.next().find('label')) : self.trimLabel($parent.prev().find('label'));
      self.copyValueFromParent({ parentFieldLabel: label });
    };
    $src.off('.parent-child');
    $src.find('select, input.hasDatePicker').off('.parent-child');

    $src.on('blur.parent-child', triggerEls, copyValue);

    $src.find("select")
      .on('change.parent-child', copyValue);

    //Date changes should be captured and fills the child entries.
    $src.find('input.hasDatePicker, input[type="checkbox"]')
      .on('change.parent-child', copyValue);

    var lookupFields = $src.filter('.autocomplete_dropdown');
    var lookupElements = lookupFields.find('[data-power-select-id]');
    lookupElements.off('update.parent-child');
    lookupElements.on('update.parent-child', copyValue);

    var lookupClearButtons = lookupFields.filter('.custom_lookup_bigint').find('.lookup-field-clear');
    lookupClearButtons.off('click.parent-child');
    lookupClearButtons.on('click.parent-child', function() {
      var field = $(this).closest('.custom-field');
      self.getDependentFields(field, function(field) {
        $(field)[0].querySelector('.lookup-field-clear').click();
      });
    }); 
  },

  // Checks child dropdown to have parent options to fill parent's value
  // dropdown options comparison logic is updated to support BR set/remove options in parent field (fix of FS-98182)
  // TODO: check only the parent selected options existance in child, to support BR set/remove options in child field as well
  dropdownComparison: function (parentDropdownContainer, childDropdownContainer, multiselectOptionMapppings) {
    var getOptions = function (container) {
      if ($(container).hasClass('nested_field')) {
        return $(container).find('> .control-element > select').children();
      }
      return $(container).find('select').children();
    };
    var parentOptions = getOptions(parentDropdownContainer);
    var childOptions = getOptions(childDropdownContainer);
    var childOptionsTexts = [];
    var childOptionsTextValueMap = {};
    var isMultiselectDropdown = parentOptions.parent().hasClass('ps-multiple') && childOptions.parent().hasClass('ps-multiple');
    for (var k = 0; k < childOptions.length; k++) {
      var childOptionText = childOptions[k].innerText;
      childOptionsTexts.push(childOptionText);
      childOptionsTextValueMap[childOptionText] = childOptions[k].value;
    }
    // return false if child does not contain parent option
    for (var l = 0; l < parentOptions.length; l++) {
      var parentOptionText = parentOptions[l].innerText;
      if (childOptionsTexts.indexOf(parentOptionText) === -1) {
        return false;
      } else if (isMultiselectDropdown){
        multiselectOptionMapppings[parentOptions[l].value] = childOptionsTextValueMap[parentOptionText];
      }
    }
    return true;
  },

  // Auto fills matching child field(s) for the given parent field(s)
  copyFromParentToChildItems: function (parentLabels, childLabels, childList, parentLabelIndex) {
    var self = this;
    var $childLi = $(childList).find('.custom-field').not('.static_rich_text, .custom_attachment');
    var $parentLi = this.parentContainerEl.find('.custom-field').not('.static_rich_text, .custom_attachment');
    var triggerFormulaOperandUpdated = function ($el) {
      if (!$el || !$el.length) return;
      // formula-field.js listens via delegated events and reacts to `formulaOperandUpdated`
      var $triggerEl = $el.closest('[data-field-name]');
      if (!$triggerEl.length) $triggerEl = $el;
      $triggerEl.trigger('formulaOperandUpdated');
      // trigger change event for expression-validation-util to handle server-inline-errors
      $triggerEl.trigger('change');
    };
    var getAfClassName = function (el) {
      var filteredList = [];
      var filterAfTriggerClass = function (cls) { return self.afTriggerClasses.includes(cls) ? cls : null; };
      for (var i = 0; i < $(el)[0].classList.length; i++) {
        var res = filterAfTriggerClass($(el)[0].classList[i]);
        if (res) {
          filteredList.push(res);
        }
      }
      return filteredList;
    };

    var hasAnyChildFieldChanges = false;
    parentLabels.each(function (a) {
      var index = $.inArray(a, childLabels);
      if (index > -1) {
        var par_element = $($parentLi[parentLabelIndex]);
        var which_child = $($childLi[index]);
        if(which_child.hasClass('noParentChildAutofill')){ // ignore BR disabled/hidden fields
          return false;
        }
        
        if (par_element.hasClass('autocomplete_dropdown')) {

          var hasSameFieldType = self.hasSameFieldType(par_element, which_child);
          var hasSameDataSource = self.hasSameDataSource(par_element, which_child);
    
          if (hasSameFieldType && hasSameDataSource) {

            var fieldType = par_element.data('type');

            if (fieldType === 'custom_lookup_bigint') {
              var hasValue = par_element.find('.autocomplete-mask-element').val() !== '';
              if (hasValue) {
                var parentValue = par_element.find('[data-power-select-id]').powerselect('value');
                which_child.find('[data-power-select-id]').powerselect('setSearchFieldValue', parentValue);
                triggerFormulaOperandUpdated(which_child.find('[data-power-select-id]'));
                hasAnyChildFieldChanges = true;
              }
            } else if (fieldType === 'custom_multi_lookup') {
              var idValues = par_element.find('[data-power-select-id]').powerselect('idValues');
              var valueList = par_element.find('[data-power-select-id]').powerselect('valueList');
              which_child.find('[data-power-select-id]').powerselect('setMultiSelectSearchValue', idValues, valueList);
              triggerFormulaOperandUpdated(which_child.find('[data-power-select-id]'));
              hasAnyChildFieldChanges = true;
            }

          }
        } else {
          var canAutoFill = self.afTriggerClasses.some(function (cls) { return par_element.hasClass(cls) && which_child.hasClass(cls); });
          if (canAutoFill) {
            var domEl = self.afTriggerClassDomTypeMapping[getAfClassName(which_child)];                         // 'input' | 'textarea' | 'select'
            var $src = par_element.hasClass('nested_field') ? par_element.find('> .control-element > ' + domEl) : par_element.find(domEl);
            var $target = which_child.hasClass('nested_field') ? which_child.find('> .control-element > ' + domEl) : which_child.find(domEl);
            var isDropdown = (domEl === 'select');
            var multiselectOptionMapppings = {};
            var areDropdownsContainsCommonOptions = self.dropdownComparison(par_element, which_child, multiselectOptionMapppings);
           var setDropdownVal = function () {
              if ($target.hasClass('power-select')) {
                if($src.hasClass('ps-multiple') && $target.hasClass('ps-multiple')){ // multiselect target and source value has ids which is different.
                    var multi_choices = [], ms_options = $src.powerselect('value');
                    for (var i = 0; i < ms_options.length; i++) {
                      multi_choices.push(multiselectOptionMapppings[ms_options[i]]);
                     }
                     var ms_target = $target.powerselect();
                     ms_target.valueList = multi_choices;
                     ms_target.renderMultiSelect(true);  // Set multiselect options from parent
                     $target.val(multi_choices).valid()
                     hasAnyChildFieldChanges = true;
                    }
                else if ($target.val() !== $src.val()) {
                  $target.val($src.val()).trigger('change', 'CHANGE_TYPE_PROGMATIC');
                  triggerFormulaOperandUpdated($target);
                  hasAnyChildFieldChanges = true;
                }
                  $childLi = $(childList).find('.custom-field').not('.static_rich_text, .custom_attachment');
                 childLabels = self.getLabelValues($childLi.find("label:eq(0)"));
              }
              else {
                $target.val($src.val());
                triggerFormulaOperandUpdated($target);
                hasAnyChildFieldChanges = true;
              }
            };
            if (isDropdown)
              (areDropdownsContainsCommonOptions ? setDropdownVal() : null)
            else if ($target.length === $src.length) {
              $target.each(function (i, el) {
                if ($($src).attr('type') === 'checkbox') {
                  $(el).prop('checked', $($src).is(':checked'));
                  triggerFormulaOperandUpdated($(el));
                }
                else if ($($src).parents('.rich_text').length > 0) {
                  var textarea = $(el).parents('.rich_text').find('textarea')[0];
                  var editorInstance = textarea && textarea['data-froala.editor'];
                  if (editorInstance) {
                    editorInstance.html.set($($src[i]).html());
                    editorInstance.events.trigger('contentChanged');
                  }
                }
                else {
                  $(el).val($($src[i]).val());
                  triggerFormulaOperandUpdated($(el));
                }
              });
              $target.length && (hasAnyChildFieldChanges = true);
            }
          }
        }
      }
      parentLabelIndex++;
    });
    
    if(window.serviceRequestBRFormValidator){
      var itemId = $(childList).attr('id').replace('bundle-item-fields-','');
      //Executing Business rules only if any child field is changed
      hasAnyChildFieldChanges && itemId && serviceRequestBRFormValidator.executeBusinessRules(itemId)
    }
  },
  // Returns cleaned value of the given label elements
  getLabelValues: function (labelEls) {
    var trimmedLabels = [];
    labelEls.each(function () {
      trimmedLabels.push($(this).text().replace('*', '').trim());
    });
    return trimmedLabels;
  },

  // Module based DOM parsing to prepare data for autofill from given parent to all given children ( [parent:child] = [1:N] )
  copyValueFromParent: function (options) {
    var parentLabel = [options.parentFieldLabel];
    var parentLabelIndex = $.inArray(parentLabel[0], this.parentLabels);
    var $childListItems;
    $childListItems = this.childContainerEl.find(".bundle-section");
    var childListItemsCount = $childListItems.length;

    for (var i = 0; i < childListItemsCount; i++) {
      var $childListItem = $($childListItems[i]);
      /**
       * Using setTimeout to break up large tasks into smaller ones, allowing the main thread to run more efficiently.
       * Without setTimeout, the combined childCopyFromParent operations would form a large task that blocks the main thread and causes the page to freeze.
      */
      setTimeout(this.deferredCopyFromParent.bind(this, $childListItem, {parentLabel, parentLabelIndex}), 0)
    }
  },

  // Prepare data for autofill from all parents to all given children ( [parent:child] = [N:N] )
  copyValueFromAllParents: function (options) {
    var $child = $(options.childEl).find('.bundle-fields');
    var childLabels = this.getLabelValues($child.find(".custom-field").not('.static_rich_text, .custom_attachment').find("label:eq(0)"));

    this.copyFromParentToChildItems(this.collectAutoFillableValues(), childLabels, $child, 0);
  },

  getDependentFields: function(field, callback) {
    var self = this;
    var dependentFields = [];

    var labelElement = $(field)[0].querySelector('.control-label label');
    var label = this.trimLabel(labelElement);
    
    var additionalItems = this.childContainerEl.find('.bundle-section');
    additionalItems.each(function() {
      var fieldsContainer = this.querySelector('.bundle-fields');
      var fields = $(fieldsContainer).find('.custom-field').not('.static_rich_text, .custom_attachment').not('.noParentChildAutofill');

      var sameLabelFields = $.grep(fields, function(field) {
        var labelElement = field.querySelector('.control-label label');
        return self.trimLabel(labelElement) === label;
      });
      if (sameLabelFields.length === 0) return;

      var sameLabelfield = sameLabelFields[0];
      var hasSameFieldType = self.hasSameFieldType(sameLabelfield, field);
      var hasDataSource = self.hasDataSource(sameLabelfield);
      var hasSameDataSource = self.hasSameDataSource(sameLabelfield, field);
      if (hasSameFieldType && (!hasDataSource || hasSameDataSource)) {
          dependentFields.push(sameLabelfield);
      
          if (callback) {
            callback(sameLabelfield);
          }
      }
    });

    return dependentFields;
  },

  hasSameFieldType: function(field1, field2) {
    return $(field1).data('type') === $(field2).data('type');
  },

  hasDataSource: function(field) {
    return $(field).find('[data-power-select-id]').data('dataSource') != null;
  },

  hasSameDataSource: function(field1, field2) {
    var field1DataSource = $(field1).find('[data-power-select-id]').data('dataSource');
    var field2DataSource = $(field2).find('[data-power-select-id]').data('dataSource');
    return field1DataSource === field2DataSource;
  },

  trimLabel: function(element) {
    return $(element).length > 0 && $(element).text().replace('*', '').trim(); 
  },
  deferredCopyFromParent: function($childListItem, parentData){
    //* $childListItem have ref to dom so we can get latest field labels on execution of setTimeout - getting latest field labels is important on nest field scenarios
    var childTarget = $childListItem.find('.bundle-fields');
    var childLabels = $(childTarget).find(".custom-field").not('.static_rich_text, .custom_attachment').find("label:eq(0)");
    childLabels = this.getLabelValues(childLabels);
    //invoking copyFromParentToChildItems only if there are common fields
    childLabels && childLabels.length && this.copyFromParentToChildItems(parentData.parentLabel, childLabels, childTarget, parentData.parentLabelIndex);
  }
};
