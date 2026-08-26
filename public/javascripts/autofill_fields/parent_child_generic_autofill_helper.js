window.AutofillFields = window.AutofillFields || {};

/**
 * CLASS : PARENT CHILD GENERIC AUTOFILL HELPER
 * Autofills values of certain fields from parent form into possible fields in child form
 * Ex: if parent field is text with label as 'Department', it will find all the child fields with same label and 
 *     if that field is text or paragraph or dropdown it will get autofilled.
 * 
 * Supported autofill mappings from parent to child: 
 *     Parent field                   Child fields
 *     1. text                  --->  text, paragraph, dropdown
 *     2. paragraph             --->  paragraph, text, dropdown
 *     3. dropdown              --->  dropdown, paragraph, text
 *     4. autocomplete_dropdown --->  dropdown, text, paragraph
 * 
 * Supported autofill types          : text | paragraph | dropdown
 * Supported autofill trigger events : 'change' event for text | paragraph | dropdown | autocomplete_dropdown
 *
 * @param options {parentContainerEl, childContainerEl, autoFillTriggerParent, preventAutoFillTriggerChild, afTriggerClasses, afTriggerClassTargetDomTypeMapping, afTriggerClassSrcDomTypeMapping, afFieldMappings, afTriggerEls}
 * @constructor
 */
AutofillFields.ParentChildGenericAutofillHelper = function(options) {

    // Define defaults
    var defaultValues = {
        parentContainerEl: '',
        childContainerEl: '',
        autoFillTriggerParent: '',
        preventAutoFillTriggerChild: '',
        afTriggerClasses: [ 'text', 'paragraph', 'dropdown' ], // 'af' implies 'autofilleable'
        afTriggerClassTargetDomTypeMapping: { 'text': 'input', 'paragraph': 'textarea', 'dropdown': 'select' },
        afTriggerClassSrcDomTypeMapping: { 'text': 'input', 'paragraph': 'textarea', 'dropdown': 'span.select2-chosen', 'autocomplete_dropdown': 'span.select2-chosen' },
        afFieldMappings: {'text': ['text', 'dropdown', 'paragraph'], 'paragraph': ['paragraph', 'text', 'dropdown'], 'dropdown': ['dropdown', 'text', 'paragraph']}, // parent to child fields mapping
        afTriggerEls: [
            'input[type="text"].text',                                        // text                       
            'textarea',                                                       // paragraph
            'input[type="text"].autocomplete_dropdown',                       // autocomplete dropdown
            'select:not(".nested_field")'                                     // dropdown
        ],
        preventFieldsSelect: ['.nested_field', '.static_rich_text', '.prevent-autofill'] // fields with this class won't be prefilled
    };

    // Set defaults for input params
    options = jQuery.extend(true, {}, defaultValues, options);
    
    // below code not used now. if needed in future we can use it to prevent the autofill functionality. 
    // var canInit = jQuery(options.childContainerEl).children().length > 0;
    // if(!canInit) { return; }

    // Port each incoming valid props into instance attributes
    _.each(options, function(v, k){ this[k] = v; }, this);

    // Prepare
    this.preventFieldsSelectCombined = this.preventFieldsSelect.join();
    this.parentLabels = this.collectAutoFillableValues();
    this.hookAutoFillTriggers();
};
AutofillFields.ParentChildGenericAutofillHelper.prototype = {

    // Returns only autofilleable labels in the parent container
    collectAutoFillableValues: function() {
        var parentLabels = [],
            parentLi = this.parentContainerEl.find('>li').not(this.preventFieldsSelectCombined),
            parentListItemsCount = parentLi.length;
        for(var j = 0; j < parentListItemsCount; j++) {
            parentLabels[j] = this.trimLabel(jQuery(parentLi[j]).find('label:eq(0)'));
        }
        return parentLabels;
    },

    trimLabel: function($el) {
        return $el.text().replace('*', '').trim();
    },

    // Hooks autofill trigger event for the default ('this.afFocusOutTriggerEls', 'this.afOnChangeTigggerEls') trigger elements of the given parent and child
    hookAutoFillTriggers: function() {
        var self = this,
            $src = self.autoFillTriggerParent,
            $target = self.preventAutoFillTriggerChild,
            afEventTriggerEls = self.afTriggerEls.join();

        var copyValue = function() {
            var $parent = jQuery(this).parent();
            var label = self.trimLabel($parent.prev().find('label'));
            self.copyValueFromParent({ parentFieldLabel:label });  // autofill :: this parent --> possible matching children
        };
        $src
            .off('change', afEventTriggerEls, copyValue)
            .on('change', afEventTriggerEls, copyValue);

        var restrictPrefill = function(event, param) {
            if(!param) { 
                var $parent = jQuery(this).closest('li');  // restrict autofill for child field if manually chosen and not thorugh PROGMATIC_CHANGE event 
                $parent.addClass('prevent-autofill');
            }
        }
        $target
            .off('change', afEventTriggerEls, restrictPrefill)
            .on('change', afEventTriggerEls, restrictPrefill);
    },

    getAfClassName: function(el){
        var self = this;
        var filterAfTriggerClass = function(cls){ 
            return _.contains(self.afTriggerClasses, cls) ? cls : null; 
        };
        return _.filter(jQuery(el)[0].classList, filterAfTriggerClass);
    },

    // Auto fills possible matching child field(s) for the given parent field(s)
    copyFromParentToChildItems: function(parentLabels, childLabels, childList, parentLabelIndex) {
        var self = this,
            $childLi = jQuery(childList).find('>li').not(self.preventFieldsSelectCombined),
            $parentLi = this.parentContainerEl.find('>li').not(self.preventFieldsSelectCombined),
            index;
        parentLabels.each(function(a) {
            index = jQuery.inArray(a, childLabels);
            if(index > -1) {
                var par_element = jQuery($parentLi[parentLabelIndex]),
                    child_element = jQuery($childLi[index]),
                    targetElementClass = self.getAfClassName(child_element),
                    isValidTarget = self.isValidAfField(par_element, child_element, targetElementClass);
                if(isValidTarget) {
                    var targetClass = targetElementClass[0],
                        domEl = self.afTriggerClassTargetDomTypeMapping[targetClass],
                        srcElClass = self.findParentElement(par_element, targetClass);
                    if(srcElClass) {
                        var $src = jQuery(par_element).find(self.afTriggerClassSrcDomTypeMapping[srcElClass]),
                            $target = child_element.find(domEl),
                            isDropdown = (domEl === 'select'),
                            value;
                        if(isDropdown) {
                            if(srcElClass === 'text' || srcElClass === 'paragraph') {
                                value = $src.val();
                            } else if(srcElClass === 'autocomplete_dropdown'){
                                value = self.getTextValue($src);
                            } else {
                                value = jQuery(par_element).find('select').val();
                            }
                            self.setDropdownValue($target, value);
                        } else if(targetClass === 'text' || targetClass === 'paragraph') {
                            if(srcElClass === 'autocomplete_dropdown' || srcElClass === 'dropdown') {
                                $target.val(self.getTextValue($src));
                            } else {
                                $target.val($src.val());
                            } 
                        }
                    }
                }
            }
            parentLabelIndex++;
        });
    },

    isValidAfField: function(parentEl, childEl, targetElClass) {
        if(targetElClass.length > 0) {
            if(targetElClass[0] === 'dropdown') {
                var parentSelectEl = parentEl.find('select');
                return !(parentSelectEl.length > 0 && parentSelectEl[0].hasAttribute('multiple')) && this.isValidDropdownTarget(childEl);
            } else {
                return true;
            }
        } else {
            return false;
        }
    },

    isValidDropdownTarget: function(targetEl) {
        var targetSelectEl = targetEl.find('select');
        return !targetEl.hasClass('autocomplete_dropdown') && !(targetSelectEl.length > 0 && targetSelectEl[0].hasAttribute('multiple'));
    },

    setDropdownValue: function($targetEl, choice) {
        if($targetEl.data('select2')){
            $targetEl.select2('val', choice).trigger('change', 'PROGMATIC_CHANGE');
        } else {
            $targetEl.val(choice).trigger('change', 'PROGMATIC_CHANGE');
        }
    },

    getTextValue: function(field) {
        var elmValue = field.text();
        return elmValue.trim() != '...' ? elmValue : '';
    },

    findParentElement: function(par_element, targetElementClass) {
        var parentFieldMatchingClass = this.afFieldMappings[targetElementClass],
            parentFieldClassList = jQuery(par_element)[0].classList,
            selectedParentFieldClass;
        jQuery.each(parentFieldClassList, function(index, className){
            if(parentFieldMatchingClass.indexOf(className) > -1) {
                selectedParentFieldClass = className;
                if(parentFieldClassList.value.indexOf('autocomplete_dropdown') > -1) {
                    selectedParentFieldClass = 'autocomplete_dropdown';
                }
                return false;
            }
        });
        return selectedParentFieldClass;
    },

    getLabelValues: function(labelEls) {
        var self = this,
            trimmedLabels = [];
        labelEls.each(function(){
            trimmedLabels.push(self.trimLabel(jQuery(this)));
        });
        return trimmedLabels;
    },

    // Autofill from a given parent to all possible children fields ( [parent:child] = [1:N] )
    copyValueFromParent: function(options) {
        var parentLabel = [ options.parentFieldLabel ],
            parentLabelIndex = jQuery.inArray(parentLabel[0], this.parentLabels),
            $childListItems, childListItemsCount, childTarget, childLabels;

        $childListItems = this.childContainerEl.find('.single-items [id$="-fields-wrapper"]');

        childListItemsCount = $childListItems.length;
        for(var i = 0; i < childListItemsCount; i++) {
            childLabels = jQuery($childListItems[i]).find('> li').not(this.preventFieldsSelectCombined).find('label:eq(0)');
            childTarget = $childListItems[i];
            childLabels = this.getLabelValues(childLabels);
            this.copyFromParentToChildItems(parentLabel, childLabels, childTarget, parentLabelIndex);
        }
    },

    // Prepare data for autofill from all parents to all given children ( [parent:child] = [N:N] )
    copyValueFromAllParents: function(options) {
        var $child = jQuery(options.childEl).not(this.preventFieldsSelectCombined),
            childLabels = this.getLabelValues($child.find('label:eq(0)'));
        this.copyFromParentToChildItems(this.parentLabels, childLabels, $child.parent(), 0);
    },
    
    // prefill parent form with the static field values
    afStaticValuesToParentForm: function(initiatorValues) {
        var self = this;
        if(initiatorValues.field_data.length > 0) {
            var $targetFormFields = jQuery('#hr-form').find('> li').not(self.preventFieldsSelectCombined);
            if($targetFormFields.length > 0) {
                var $targetLi, fieldIndex, targetLiClass, $targetEl, targetFieldLabels = [];
                targetFieldLabels = self.getLabelValues($targetFormFields.find('> .control-label label'));
                jQuery.each(initiatorValues.field_data, function(index, fieldObj) {
                    fieldIndex = targetFieldLabels.indexOf(fieldObj.label);
                    if(fieldIndex > -1) {
                        $targetLi = $targetFormFields[fieldIndex];
                        targetLiClass = self.getAfClassName($targetLi);
                        if(targetLiClass.length > 0) {
                            $targetEl = jQuery($targetLi).find(self.afTriggerClassTargetDomTypeMapping[targetLiClass[0]]);
                            if(targetLiClass[0] === 'dropdown') {
                                if(self.isValidDropdownTarget(jQuery($targetLi))) {
                                    self.setDropdownValue($targetEl, fieldObj.value);
                                }
                            } else {
                                $targetEl.val(fieldObj.value);
                            }
                        }
                    }
                });
            }
        }
    },

    // prefill child service item form with the static field values
    afStaticValuesToChildItems: function(options) {
        var self = this,
            $targetItems = options.childContainerEls,
            initiatorValues = options.initiatorValues.field_data;
        if($targetItems.length > 0 && initiatorValues.length > 0) {
            var $targetLi, $targetFieldLabel, srcFieldObj, targetLiClass, $targetEl, $targetItemsLi;
            jQuery.each($targetItems, function(index, item){
                $targetItemsLi = jQuery(item).find('[id$="-fields-wrapper"] > li').not(self.preventFieldsSelectCombined);
                jQuery.each($targetItemsLi, function(index, fieldLi) {
                    $targetLi = jQuery(fieldLi);
                    $targetFieldLabel = self.trimLabel($targetLi.find('label:eq(0)'));
                    srcFieldObj = _.find(initiatorValues, function(fieldObj) {
                        return fieldObj.label === $targetFieldLabel;
                    });
                    if(srcFieldObj) {
                        targetLiClass = self.getAfClassName($targetLi);
                        if(targetLiClass.length > 0) {
                            $targetEl = jQuery($targetLi).find(self.afTriggerClassTargetDomTypeMapping[targetLiClass[0]]);
                            if(targetLiClass[0] === 'dropdown') {
                                if(self.isValidDropdownTarget($targetLi)) {
                                    self.setDropdownValue($targetEl, srcFieldObj.value);
                                }
                            } else {
                                $targetEl.val(srcFieldObj.value);
                            }
                            // prevent autofill if value is set for the field
                            if($targetEl.val() != '') {
                                $targetEl.closest('li').addClass('prevent-autofill'); 
                            }
                        }
                    }
                });
            });
        }
    }
};