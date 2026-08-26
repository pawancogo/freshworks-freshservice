var TableInlineEdit = ProtoClass.create({
    initialize: function(opts) {
        var items = opts.items;
        var fieldName = opts.fieldName;
        var allocatedCount = opts.allocatedCount;
        var events = ['click', 'focusout', 'change', 'mousedown'];
        this.eventNamespace = "inlineEditEvent";
        this.perUnitVal = '1';
        this.$container	= jQuery('.items-table-wrapper');
        this.nsEvents = {};

        // These params are used when user adds a row to the table
        var defaultParams = {
            name: '',
            item_count: 1,
            cost: 0,
            pricing_model: 1,
            comments: '',
        };

        var pricingModelMappings = {
            1: I18n.t('js_translations.cmdb.per_unit'),
            2: I18n.t('js_translations.cmdb.fixed'),
            3: I18n.t('js_translations.cmdb.one_time')
        };

        //make first item count mandatory if contract already allocated
        if(items[0]){
            items[0].isCountRequired = allocatedCount;
        }

        this.options = {
            items: items, 
            fieldName: fieldName,
            defaultParams: defaultParams,
            allocatedCount: allocatedCount,
            pricingModelMappings: pricingModelMappings
        };

		events.each(jQuery.proxy(function(e) {
            this.nsEvents[e] = e + '.' + this.eventNamespace; 
        },this));

        this.nsEvents.clickOrFocus = 'click.inlineEditEvent focus.inlineEditEvent';
    },

    initTable: function() {
        this.$container.html(HBSUtils.getTemplate('table_inline_edit/table')(this.options));
        
        this.detachEvents();
        this.attachEvents();
        this.showHideAddItem();
    },

    validate: function(element, inputVal) {
        var isPositiveNumber = _.isEmpty(inputVal) || (inputVal >= 0);
        var isPositiveInteger = _.isEmpty(inputVal) || /^(?:[0-9]*)$/.test(inputVal);
        var isGreaterThanAllocated = (inputVal >= element.find('.input').attr('min'));
        
        return element.find('.input').hasClass('whole_number')
            ? isPositiveInteger && isGreaterThanAllocated
            : isPositiveNumber;
    },

    showHideAddItem: function() {
        var restrictAdd = this.$container.find('tbody tr:visible').length > 100;
        this.$container.find('tbody tr:last-child').toggleClass('hide', restrictAdd);
    },

    detachEvents: function() {
        this.$container.off(this.eventNamespace);
    },

    attachEvents: function() {
        // Show input fields on focus
        this.$container.on(this.nsEvents.clickOrFocus, '.display-box', function() {
            var element = jQuery(this);
            var editBox = element.parents('td').find('.edit-value');
            var isPriceModel = element.parents('td').hasClass('pricing-model');

            var inputBox = isPriceModel 
                ? editBox.find("select.input") 
                : editBox.find(".input");

            element.hasClass('show-value')
                ? element.addClass('hide')
                : element.parent('.show-value').addClass('hide');

            editBox.removeClass('hide');

            if(isPriceModel) {
                inputBox.select2('open');
            } else {
                inputBox.removeAttr('disabled').focus();
            }
        });

        // Show error message only on focus
        this.$container.on(this.nsEvents.clickOrFocus, '.edit-value .input', jQuery.proxy(function(event) {
            var element = jQuery(event.currentTarget);
            var $parentTd = element.parents('td');
            var $parentTr = element.parents('tr');
            var isPerUnit = $parentTr.find('.pricing-model select.input').val() === this.perUnitVal;

            this.$container.find('label.error').hide();
            $parentTd.find('label.error').show();
            if(!element.hasClass('error') && !isPerUnit) {
                $parentTd.find('.unlimited-popover').removeClass('hide');
            }
        },this));

        // Add unlimited pill to cost field
        this.$container.on(this.nsEvents.mousedown, '.unlimited-popover .option', function() {
            var element = jQuery(this);
            var $parentTd = element.parents('td');
            var editBox = $parentTd.find('.edit-value');
            var showBox = $parentTd.find('.show-value');
            var unlimitedPill = $parentTd.find('.unlimited-pill');
            var popover =  element.parent('.unlimited-popover');

            editBox.addClass('hide');
            editBox.find('.input').attr('disabled', true);
            unlimitedPill.removeClass('hide');
            showBox.hide();
            popover.addClass('hide');
        });

        // Remove unlimited pill from cost field
        this.$container.on(this.nsEvents.click, '.unlimited-pill .close-icon', function() {
            var element = jQuery(this);
            var $parentTd = element.parents('td');
            var editBox = $parentTd.find('.edit-value');
            var showBox = $parentTd.find('.show-value');
            var unlimitedPill = element.parent('.unlimited-pill');

            editBox.removeClass('hide');
            editBox.find('.input').removeAttr('disabled').focus();
            unlimitedPill.addClass('hide');
            showBox.removeAttr('style').addClass('hide');
        });

        // Show normal table cell on focus out of the input fields
        this.$container.on(this.nsEvents.focusout, '.edit-value', jQuery.proxy(function(event) {
            var element = jQuery(event.currentTarget);
            var $parentTd = element.parent('td');
            var showBox = $parentTd.find('.show-value');
            var displayBox = $parentTd.find('.display-box');
            var isPriceModel = $parentTd.hasClass('pricing-model');
            var inputVal = element.find('.input').val();
            var hasValidation = element.find('.input').hasClass('valdate');
            var isValid = this.validate(element, inputVal);

            element.parents('td').find('.unlimited-popover').addClass('hide');

            var inputText = isPriceModel 
                ? element.find('select.input option:selected').text()
                : inputVal;

            if(!hasValidation || isValid) {
                element.addClass('hide');
                showBox.removeClass('hide');
            }

            displayBox.text(inputText);
        }, this));
        
        this.$container.on(this.nsEvents.change, '.pricing-model .edit-value', jQuery.proxy(function(event) {
            var element = jQuery(event.currentTarget);
            var $parentTr = element.parents('tr');
            var costPlaceholder = $parentTr.find('.unit-value');
            var isUnlimited = !$parentTr.find(".unlimited-pill").hasClass('hide');
            var isPerUnit = element.find('select.input').val() === this.perUnitVal
            var inputText = isPerUnit ? element.find('select.input option:selected').text() : '';

            if(isPerUnit && isUnlimited) {
                $parentTr.find(".count .input").val('1');
                $parentTr.find(".unlimited-pill .close-icon").trigger('click');
            }

            costPlaceholder.text(inputText);
        }, this));

        // Add a row to table
        this.$container.on(this.nsEvents.click, '.add-item', jQuery.proxy(function() {

            jQuery(HBSUtils.getPartials('table_inline_edit')['_row_item']({
                item: this.options.defaultParams,
                allocatedCount: 0,
                pricingModelMappings: this.options.pricingModelMappings,
                index: this.$container.find('tr').length
            })).
            insertBefore('.items-table-wrapper tbody tr:last-child');

            this.showHideAddItem();
        }, this));

        // remove a row from table
        this.$container.on(this.nsEvents.click, '.rounded-minus-icon',jQuery.proxy(function(event) {
            var row = jQuery(event.currentTarget).parents('tr');
            var id = row.data('id');
            row.find('.input').attr('disabled', true);

            if(id) {
                // Data destroy added on delete of existing table rows 
                row.attr('data-destroy', true).addClass('hide');
            } else {
                // Data ignore added on delete of newly added table rows which are to be ignored
                row.attr('data-ignore', true).addClass('hide');
            }

            this.showHideAddItem();
            
        }, this));
    }
});