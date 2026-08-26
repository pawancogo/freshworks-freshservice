window.AgentReqCommon = window.AgentReqCommon || {};

/**
 * CLASS : PARENT CHILD AUTOFILL HELPER
 * Autofills values of certain defined fields from parent form into matching fields in child form
 *
 * @author: Vignesh Kumar <vignesh.kumar@freshworks.com>
 *
 * Supported autofill types          : text | paragraph | number | decimal | dropdown
 * Supported autofill trigger events : 'focus-out' for text fields | 'change' for dropdowns
 *
 * @param options {parentContainerEl, childContainerEl, autoFillTriggerParent, module, afTriggerClasses, afTriggerClassDomTypeMapping, afTriggerElements}
 * @constructor
 */
AgentReqCommon.ParentChildAutoFillHelper = function(options) {
    "use strict";

    // Define defaults
    var defaultValues = {
        parentContainerEl: '',
        childContainerEl: '',
        autoFillTriggerParent: '',
        module: '',
        afTriggerClasses: [ 'text', 'paragraph', 'checkbox', 'number', 'decimal', 'dropdown', 'date', 'multi_select_dropdown', 'custom_lookup_bigint', 'custom_multi_lookup' ],// 'af' implies 'autofilleable'
        afTriggerClassDomTypeMapping: { 'text': 'input', 'checkbox': 'input:not([type=hidden])', 'number': 'input', 'decimal': 'input', 'paragraph': 'textarea', 'dropdown': 'select', 'date': 'input', 'multi_select_dropdown': 'select' },
        afTriggerElements: [
            "> input[type='text']:not('.select2-input')",                        // text | number | decimal
            "> .date_time_box > input[type='text']",                             // date field (including date and time)
            "> input[type='email']",                                             // email (seeded field in onboarding case only)
            "> textarea"                                                         // paragraph; dropdown - will be handled separately via change event hook
        ],
        canInit: false,
        select2_li: [".select2-search-field" ,".select2-no-results", ".select2-search-choice"],
        dynamicAutopopulate: false
    };

    // Set defaults for input params
    options = jQuery.extend(true, {}, defaultValues, options);                   // Similar to _.defaults(options, defaultValues);

    // Abort if no target elements
    var canInit = options.canInit || jQuery(options.childContainerEl).children().length > 0;
    if(!canInit) { return; }

    // Port each incoming valid props into instance attributes
    _.each(options, function(v, k){ this[k] = v; }, this);

    // Prepare
    this.parentLabels = this.collectAutoFillableValues();                        // auto-filleable parent labels
    this.hookAutoFillTriggers();
    this.listenDynamicSectionsEvent();
};
AgentReqCommon.ParentChildAutoFillHelper.prototype = {
    listenDynamicSectionsEvent: function() {
        var self = this;
        jQuery(document).off('dynamicSectionAutopopulate').on('dynamicSectionAutopopulate', function() {
            //will trigger only when parent dynamic section changes
            self.autoFillTriggerParent = jQuery(".main > ul.custom-fields .catalog_section li");
            self.dynamicAutopopulate = true;                      
            self.parentLabels = self.collectAutoFillableValues(); 
            self.hookAutoFillTriggers();
        });
    },

    // Returns only autofilleable labels (matching autofilleable classes) in the parent container
    collectAutoFillableValues: function() {
        var _parentLabels = [];
        var parentLi = this.parentContainerEl.find(">li").not(this.select2_li.join());
        if(this.autopopulateSectionField){
            parentLi = this.parentContainerEl.find(">li, .catalog_section > li").not(this.select2_li.join());
        }
        var parentListItemsCount = parentLi.length;
        for(var j = 0; j < parentListItemsCount; j++) {
            var $li = jQuery(parentLi[j]);
            var isAutoFillableTrigger = _.any(this.afTriggerClasses, function(cls){ return $li.hasClass(cls); });
            _parentLabels[j] = isAutoFillableTrigger ? $li.find("label:first").text().replace('*','').trim() : null;
        }
        return _parentLabels;
    },

    // Hooks autofill trigger event for the default ('this.afTriggerElements') trigger elements of the given parent
    hookAutoFillTriggers: function() {
        var self = this;
        var $src = this.autoFillTriggerParent;
        var triggerEls = self.afTriggerElements.join();
        var trimLabel = function($el){ return $el.length > 0 && $el.text().replace('*', '').trim(); };
        var copyValue = function() {
            var $parent = jQuery(this).parent();
            var label = trimLabel($parent.find('label:eq(0)')) || trimLabel($parent.prev().find('label')) || trimLabel($parent.prev('label')); // Service-catalog flow || Emp.Onb flow || datetimebox field
            self.copyValueFromParent({ parentFieldLabel:label }); // autofill :: this parent --> all matching children
        };
        $src.find("select:not('.nested_field')").select2();
        $src
            .off('blur', triggerEls, copyValue)
            .on('blur', triggerEls, copyValue);
        $src
            .off('change', "select:not('.nested_field')", copyValue)
            .on('change', "select:not('.nested_field')", copyValue);
        if(this.autopopulateSectionField) {
            $src
                .off('change', "input[type='checkbox']", copyValue)
                .on('change', "input[type='checkbox']", copyValue);
        }
        var lookupFields = $src.filter('.custom_lookup_bigint, .custom_multi_lookup').children('input');
        lookupFields.off('change.autofill');
        lookupFields.on('change.autofill', copyValue);
    },

    // Checks parent-child dropdowns for same count, same values, same order options
    dropdownComparison: function(parentDropdownContainer, childDropdownContainer, multiselectOptionMapppings) {
        var getOptions = function(container){ return jQuery(container).find('select').children(); };
        var parentOptions = getOptions(parentDropdownContainer);
        var childOptions = getOptions(childDropdownContainer);
        var parentOptionsCount = parentOptions.length;
        var	childOptionsCount = childOptions.length;
        if(parentOptionsCount === childOptionsCount) {                                                          // Same count ?
            for(var k = 0; k < parentOptionsCount; k++) {
                if(jQuery(parentOptions[k]).text() !== jQuery(childOptions[k]).text()) {                        // Same value, same order ?
                    return false;
                }
              else if(parentOptions[k].parentElement.hasAttribute('multiple') && childOptions[k].parentElement.hasAttribute('multiple')) {
                   multiselectOptionMapppings[parentOptions[k].value] = childOptions[k].value;
               }
            }
            return true;
        }
    },

    // Auto fills matching child field(s) for the given parent field(s)
    copyFromParentToChildItems: function(parentLabels, childLabels, childList, parentLabelIndex) {
        var self = this;
        var $childLi = jQuery(childList).find(">li").not(this.select2_li.join());
        var $parentLi = this.parentContainerEl.find('>li');
        if(this.autopopulateSectionField) {
            $childLi = jQuery(childList).find(">li, .catalog_section >li").not(this.select2_li.join());
            $parentLi = this.parentContainerEl.find('>li, .catalog_section >li');
        }
        var getAfClassName = function(el){
            var filterAfTriggerClass = function(cls){ return _.contains(self.afTriggerClasses, cls) ? cls : null; };
            return _.filter(jQuery(el)[0].classList, filterAfTriggerClass);
        };
        parentLabels.each(function(a) {
            var index = jQuery.inArray(a, childLabels);
            if(index > -1) {
                var par_element = jQuery($parentLi[parentLabelIndex]);
                var which_child = jQuery($childLi[index]);
                if(which_child.hasClass('noParentChildAutofill')){ // ignore BR disabled/hidden fields
                    return false;
                }
                if (par_element.hasClass('custom_lookup_bigint') || par_element.hasClass('custom_multi_lookup')) {
                    var hasSameFieldType = self.hasSameFieldType(par_element, which_child);
                    var hasSameDataSource = self.hasSameDataSource(par_element, which_child);

                    if (hasSameFieldType && hasSameDataSource) {
                        var parentElementData = par_element.find('.select2-container').select2('data');
                        which_child.find('.select2-container').select2('data', parentElementData, true);
                    }
                } else {
                    var canAutoFill = _.any(self.afTriggerClasses, function(cls) { return par_element.hasClass(cls) && which_child.hasClass(cls); });
                    if(canAutoFill) {
                        var domEl = self.afTriggerClassDomTypeMapping[getAfClassName(which_child)];                         // 'input' | 'textarea' | 'select'
                        var $src = par_element.find(domEl);
                        var $target = which_child.find(domEl);
                        var isDropdown = (domEl === 'select');
                        var multiselectOptionMapppings = {};
                        var areDropdownsEqual = self.dropdownComparison(par_element, which_child, multiselectOptionMapppings);
                        var setDropdownVal = function() { 
                            if($target.data('select2')){
                                var choices = $src.select2('val');
                                if($src.attr('multiple') && $target.attr('multiple')){
                                    choices = [];
                                    var ms_options = $src.select2('val');
                                    for (var i = 0; i < ms_options.length; i++) {
                                        choices.push(multiselectOptionMapppings[ms_options[i]]);
                                    }

                                }

                                $target.select2('val', choices).trigger("change");
                        }
                        else{
                            $target.val($src.val()).trigger("change");
                        }
                        };
                        if(isDropdown)
                            (areDropdownsEqual?setDropdownVal():null)
                        else if ($target.length === $src.length) {
                            // SetTimeout 0 - Waiting for parent Date only field to update hidden time field as '12:00 AM' before copying | Agent SR Page
                            setTimeout(function(){              
                                $target.each(function (i, el) { 
                                    if (self.autopopulateSectionField && $src[i].type === 'checkbox') {
                                        jQuery(el).prop('checked', jQuery($src[i]).is(':checked'));
                                    }
                                    else if($src[i].type !== 'checkbox') {
                                        jQuery(el).val( jQuery($src[i]).val() ).trigger('blur');                 // To copy both date and time fields
                                    }
                                });
                            },0);
                        }
                    }
                }
            }
            parentLabelIndex++;
        });
    },

    // Returns cleaned value of the given label elements
    getLabelValues: function(labelEls) {
        var trimmedLabels = [];
        labelEls.each(function(){
            trimmedLabels.push(jQuery(this).text().replace('*','').trim());
        });
        return trimmedLabels;
    },

    // Module based DOM parsing to prepare data for autofill from given parent to all given children ( [parent:child] = [1:N] )
    copyValueFromParent: function(options) {
        var parentLabel = [ options.parentFieldLabel ];
        var parentLabelIndex = jQuery.inArray(parentLabel[0], this.parentLabels);
        var $childListItems;
        switch(this.module) {
            case 'onboarding':
                $childListItems = this.childContainerEl.find(".single-items [id$='-fields-wrapper']");
                break;
            case 'service-catalog':
                $childListItems = this.childContainerEl.find("li.validation_mandatory"); // autofill only mandatory item fields (existing behaviour)
                break;
        }
        var childListItemsCount = $childListItems.length;
        for(var i = 0; i < childListItemsCount; i++) {
            var $childListItem = jQuery($childListItems[i]);
            var childTarget, childLabels;
            switch(this.module) {
                case 'onboarding':
                    childLabels = $childListItem.find("li").find("label:eq(0)");
                    childTarget = $childListItems[i];
                    break;
                case 'service-catalog':
                    var ul = $childListItem.find('ul.custom-fields:not(.catalog_section)');
                    //adding >li >label(before it is li>label) to avoid fetching all the nested li elements,bcz it creates problem to auto populate values to child text field next after dependent field
                    childLabels = jQuery(ul).find("> li > label, li.checkbox > div > label").not('li > label.select2-offscreen');
                    if(this.autopopulateSectionField) {
                        childLabels = jQuery(ul).find("> li > label, li.checkbox > div > label, .catalog_section >li >label, .catalog_section > li.checkbox >div >label").not('li > label.select2-offscreen');
                    }
                    childTarget = ul;
                    break;
            }
            childLabels = this.getLabelValues(childLabels);
            this.copyFromParentToChildItems(parentLabel, childLabels, childTarget, parentLabelIndex);
        }
    },

    // Prepare data for autofill from all parents to all given children ( [parent:child] = [N:N] )
    copyValueFromAllParents: function(options) {
        var $child = jQuery(options.childEl),
            childLabels = this.getLabelValues($child.find("label:eq(0)")),
            childParent = $child.parent();

        this.copyFromParentToChildItems(this.parentLabels, childLabels, childParent, 0);
        if(this.autopopulateSectionField) {
            //Autopopulate value from parent to child for dynamic fields when child item expand checkbox is clicked
            $child = childParent.find('.catalog_section').find('>li');
            if($child.length) {
                childLabels = this.getLabelValues($child.find("label:eq(0)"));
                this.copyFromParentToChildItems(this.parentLabels, childLabels, $child.parent(), 0);
            }
        }
    },

    hasSameFieldType: function(field1, field2) {
        var field1Type = field1.attr('data-field-type');
        var field2Type = field2.attr('data-field-type');
        return field1Type && field1Type === field2Type;
    },

    hasSameDataSource: function(field1, field2) {
        var field1DataSource = field1.find('[data-data-source]').attr('data-data-source');
        var field2DataSource = field2.find('[data-data-source]').attr('data-data-source');
        return field1DataSource && field1DataSource === field2DataSource;
    }
};
