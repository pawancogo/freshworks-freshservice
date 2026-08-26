/**
* @version: 1.3
* @author: Dan Grossman http://www.dangrossman.info/
* @date: 2014-01-14
* @copyright: Copyright (c) 2012-2014 Dan Grossman. All rights reserved.
* @license: Licensed under Apache License v2.0. See http://www.apache.org/licenses/LICENSE-2.0
* @website: http://www.improvely.com/
*/
/*
 * Additional Notes:
 * -----------------
 * This file is dependent on i18n.js because of the usage of I18n.t() method for strings
 * Load the i18n.js file before loading this plugin file ('/frameworks/plugins/datarangepicker.js')
 */
!function ($) {
    $(document).on('select2-open', '.monthselect.select2, .yearselect.select2', function () {
        const $select = $(this);
        const fullMonthNames = I18n.t('js_translations.months');
        const select2Instance = $select.data('select2');
        const $dropdown = select2Instance && select2Instance.dropdown;

        setTimeout(function () {
            if ($dropdown) {
                $dropdown.addClass('datepicker-dropdown');
            }

            const $items = $('.select2-results li');

            $items.each(function () {
                const $item = $(this);
                const $label = $item.find('.select2-result-label');

                const data = $.data(this, 'select2-data');
                const value = data && data.id;

                if ($label.length && value !== undefined && !isNaN(value) && $select.hasClass('monthselect')) {
                    const monthIndex = parseInt(value, 10);
                    $label
                        .text(fullMonthNames[monthIndex])
                        .attr('data-month-index', monthIndex + 1);
                }
            });
        }, 10);
    });
    var BootstrapDateRangePicker = function (element, options, cb) {

        // by default, the daterangepicker element is placed at the bottom of HTML body
        this.parentEl = 'body';

        //element that triggered the date range picker
        this.element = $(element);

        options = options || {};
        options.locale = options.locale || {};

	  var NotifyTemplate = '<div class="notify_template">'+
			'<span>' + (options.locale.notifyBefore || I18n.t('js_translations.datetimepicker.notifyBefore')) + '</span>'+
			'<select class="date_type">'+
		 	 '<option value="0">' + (options.locale.never     || I18n.t('js_translations.datetimepicker.never'))      + '</option>' +
		 	 '<option value="1">' + (options.locale.startDate || I18n.t('js_translations.datetimepicker.start_date')) + '</option>' +
		 	 '<option value="2">' + (options.locale.endDate   || I18n.t('js_translations.datetimepicker.end_date'))   + '</option>' +
			'</select>'+
			'<div class="timer_type">'+
                '<input type="text" value="" class="value_list" onkeypress="return event.charCode >= 48 && event.charCode <= 57;" />'+
				'<select class="units_list">'+
					'<option data-id="0" value="minutes">' + (options.locale.minutes || I18n.t('js_translations.datetimepicker.minute_s')) + '</option>' +
					'<option data-id="1" value="hours">'   + (options.locale.hours   || I18n.t('js_translations.datetimepicker.hour_s'))   + '</option>' +
					'<option data-id="2" value="days">'    + (options.locale.days    || I18n.t('js_translations.datetimepicker.day_s'))    + '</option>' +
					'<option data-id="3" value="weeks">'   + (options.locale.weeks   || I18n.t('js_translations.datetimepicker.week_s'))   + '</option>' +
				'</select>'+
			'</div>' +
		'</div>';

       var ITILNotifyTemplate = '<div class="itil_template">'+
            '<span>Notify </span>'+
            '<select class="itil_timer_type">'+
                '<option value="0">'       + I18n.t('js_translations.datetimepicker.never')     + '</option>' +
                '<option value="900">15 '  + I18n.t('js_translations.datetimepicker.minutes')   + '</option>' +
                '<option value="1800">30 ' + I18n.t('js_translations.datetimepicker.minutes')   + '</option>' +
                '<option value="2700">45 ' + I18n.t('js_translations.datetimepicker.minutes')   + '</option>' +
                '<option value="3600">1 '  + I18n.t('js_translations.datetimepicker.hour')      + '</option>' +
                '<option value="7200">2 '  + I18n.t('js_translations.datetimepicker.hours')     + '</option>' +
            '</select>'+
        '</div>';

        //create the picker HTML object
        var DRPTemplate = '<div class="daterangepicker dropdown-menu">' +
                '<div class="calendar left"></div>' +
                '<div class="calendar right"></div>' +
                (options.notify ? (!options.itil  ? NotifyTemplate : ITILNotifyTemplate) : "") +
                '<div class="ranges">' +
                  '<div class="range_inputs">' +
                    '<div class="daterangepicker_start_input" style="float: left">' +
                      '<label for="daterangepicker_start"></label>' +
                      '<input class="input-mini" type="text" name="daterangepicker_start" value="" disabled="disabled" />' +
                    '</div>' +
                    '<div class="daterangepicker_end_input" style="float: left; padding-left: 11px">' +
                      '<label for="daterangepicker_end"></label>' +
                      '<input class="input-mini" type="text" name="daterangepicker_end" value="" disabled="disabled" />' +
                    '</div>' +
                    '<button class="applyBtn" disabled="disabled"></button>&nbsp;' +
                    '<button class="cancelBtn"></button>' +
                  '</div>' +
                '</div>' +
              '</div>';

        this.parentEl = (typeof options == 'object' && options.parentEl && $(options.parentEl)) || $(this.parentEl);
        this.container = $(DRPTemplate).appendTo(this.parentEl);

        if(options.notify ){

					// hide time section when 'notify before' is set to 'never'
					$('.date_type').die('change').live('change',function(){
                        var $notifyRow = $(this).parent();
						if(jQuery(this).val() === "0"){
                            $notifyRow.find(".timer_type").hide();
                            $notifyRow.find(".value_list").val("");
                            $notifyRow.find(".units_list").val("minutes").trigger('change');
						}else{
                            $notifyRow.find(".timer_type").show().css("display", "inline-block");
						}
					});
        }

        //custom options
        if (typeof options != 'object')
            options = {};
        this.setOptions(options, cb);

        //apply CSS classes and labels to buttons
        var c = this.container;
        $.each(this.buttonClasses, function (idx, val) {
            c.find('button').addClass(val);
        });
        this.container.find('.daterangepicker_start_input label').html(this.locale.fromLabel);
        this.container.find('.daterangepicker_end_input label').html(this.locale.toLabel);
        if (this.applyClass.length)
            this.container.find('.applyBtn').addClass(this.applyClass);
        if (this.cancelClass.length)
            this.container.find('.cancelBtn').addClass(this.cancelClass);
        this.container.find('.applyBtn').html(this.locale.applyLabel);
        this.container.find('.cancelBtn').html(this.locale.cancelLabel);

        //event listeners
        this.container.on('mousedown', $.proxy(this.mousedown, this));

        this.container.find('.calendar')
            .on('click', '.prev', $.proxy(this.clickPrev, this))
            .on('click', '.next', $.proxy(this.clickNext, this))
            .on('click', 'td.available', $.proxy(this.clickDate, this))
            .on('mouseenter', 'td.available', $.proxy(this.enterDate, this))
            .on('mouseleave', 'td.available', $.proxy(this.updateFormInputs, this))
            .on('change', 'select.yearselect', $.proxy(this.updateMonthYear, this))
            .on('change', 'select.monthselect', $.proxy(this.updateMonthYear, this))
            .on('change', 'select.hourselect,select.minuteselect,select.ampmselect', $.proxy(this.updateTime, this));

        this.container.find('.ranges')
            .on('click', 'button.applyBtn', $.proxy(this.clickApply, this))
            .on('click', 'button.cancelBtn', $.proxy(this.clickCancel, this))
            .on('click', '.daterangepicker_start_input,.daterangepicker_end_input', $.proxy(this.showCalendars, this))
            .on('click', 'li', $.proxy(this.clickRange, this))
            .on('mouseenter', 'li', $.proxy(this.enterRange, this))
            .on('mouseleave', 'li', $.proxy(this.updateFormInputs, this));

        if (this.element.is('input')) {
            this.element.on({
                'click.daterangepicker': $.proxy(this.show, this),
                'focus.daterangepicker': $.proxy(this.show, this),
                'keyup.daterangepicker': $.proxy(this.updateFromControl, this)
            });
        } else {
            this.element.on('click.daterangepicker', $.proxy(this.show, this));
        }

        // Re-initialize Select2 for dropdowns every time the picker is shown
        this.element.on('show.daterangepicker', () => {
            setTimeout(() => {
                this.container.find('.monthselect, .yearselect').each(function() {
                    if ($(this).data('select2')) {
                        $(this).select2('destroy');
                    }
                });
                this.container.find('.monthselect, .yearselect').select2({
                    minimumResultsForSearch: Infinity,
                    dropdownCssClass: 'select2--datepicker'
                });
            }, 0);
        });

    };

    BootstrapDateRangePicker.prototype = {

        constructor: BootstrapDateRangePicker,

        setOptions: function(options, callback) {

            this.startDate = moment().startOf('day');
            this.endDate = moment().startOf('day');
            this.minDate = false;
            this.maxDate = false;
            this.dateLimit = false;

            this.showDropdowns = true;
            this.showWeekNumbers = false;
            this.timePicker = false;
            this.timePickerIncrement = 30;
            this.timePicker12Hour = current_user_time_format['default'];
            this.singleDatePicker = false;
            this.linkedCalendars = false;
            this.ranges = {};
            this.displaylocale = "en";

            this.opens = 'right';
            if (this.element.hasClass('pull-right'))
                this.opens = 'left';

            this.drops = 'down';
            if (this.element.hasClass('dropup'))
                this.drops = 'up';

            this.buttonClasses = ['btn', 'btn-small'];
            this.applyClass = 'btn-success';
            this.cancelClass = 'btn-default';

            this.format = 'MM/DD/YYYY';
            this.separator = ' - ';

            this.locale = {
                applyLabel: 'Apply',
                cancelLabel: 'Cancel',
                fromLabel: 'From',
                toLabel: 'To',
                weekLabel: 'W',
                customRangeLabel: 'Custom Range',
                daysOfWeek: moment.weekdaysMin(),
                monthNames: moment.monthsShort(),
                firstDay: 0
            };

            this.cb = function () { };

            if (typeof options.format == 'string')
                this.format = options.format;

            if (typeof options.separator == 'string')
                this.separator = options.separator;

            if (typeof options.startDate == 'string')
                this.startDate = moment(options.startDate, this.format);

            if (typeof options.endDate == 'string')
                this.endDate = moment(options.endDate, this.format);

            if (typeof options.minDate == 'string')
                this.minDate = moment(options.minDate, this.format);

            if (typeof options.maxDate == 'string')
                this.maxDate = moment(options.maxDate, this.format);

            if (typeof options.startDate == 'object')
                this.startDate = moment(options.startDate);

            if (typeof options.endDate == 'object')
                this.endDate = moment(options.endDate);

            if (typeof options.minDate == 'object')
                this.minDate = moment(options.minDate);

            if (typeof options.maxDate == 'object')
                this.maxDate = moment(options.maxDate);

            if (typeof options.applyClass == 'string')
                this.applyClass = options.applyClass;

            if (typeof options.cancelClass == 'string')
                this.cancelClass = options.cancelClass;

            if (typeof options.dateLimit == 'object')
                this.dateLimit = options.dateLimit;

            // update day names order to firstDay
            if (typeof options.locale == 'object') {

                if (typeof options.locale.daysOfWeek == 'object') {
                    // Create a copy of daysOfWeek to avoid modification of original
                    // options object for reusability in multiple daterangepicker instances
                    this.locale.daysOfWeek = options.locale.daysOfWeek.slice();
                }

                if (typeof options.locale.monthNames == 'object') {
                  this.locale.monthNames = options.locale.monthNames.slice();
                }

                if (typeof options.locale.firstDay == 'number') {
                    this.locale.firstDay = options.locale.firstDay;
                    var iterator = options.locale.firstDay;
                    while (iterator > 0) {
                        this.locale.daysOfWeek.push(this.locale.daysOfWeek.shift());
                        iterator--;
                    }
                }

                if (typeof options.locale.applyLabel == 'string') {
                  this.locale.applyLabel = options.locale.applyLabel;
                }

                if (typeof options.locale.cancelLabel == 'string') {
                  this.locale.cancelLabel = options.locale.cancelLabel;
                }

                if (typeof options.locale.fromLabel == 'string') {
                  this.locale.fromLabel = options.locale.fromLabel;
                }

                if (typeof options.locale.toLabel == 'string') {
                  this.locale.toLabel = options.locale.toLabel;
                }

                if (typeof options.locale.weekLabel == 'string') {
                  this.locale.weekLabel = options.locale.weekLabel;
                }

                if (typeof options.locale.customRangeLabel == 'string') {
                  this.locale.customRangeLabel = options.locale.customRangeLabel;
                }
            }

            if (typeof options.opens == 'string')
                this.opens = options.opens;

            if (typeof options.drops === 'string')
                this.drops = options.drops;

            if (typeof options.showWeekNumbers == 'boolean') {
                this.showWeekNumbers = options.showWeekNumbers;
            }

            if (typeof options.buttonClasses == 'string') {
                this.buttonClasses = [options.buttonClasses];
            }

            if (typeof options.buttonClasses == 'object') {
                this.buttonClasses = options.buttonClasses;
            }

            if (typeof options.showDropdowns == 'boolean') {
                this.showDropdowns = options.showDropdowns;
            }

            if (typeof options.singleDatePicker == 'boolean') {
                this.singleDatePicker = options.singleDatePicker;
            }

            if (typeof options.timePicker == 'boolean') {
                this.timePicker = options.timePicker;
            }

            if (typeof options.timePickerIncrement == 'number') {
                this.timePickerIncrement = options.timePickerIncrement;
            }

            if (typeof options.timePicker12Hour == 'boolean') {
                this.timePicker12Hour = options.timePicker12Hour;
            }

            if (typeof options.linkedCalendars === 'boolean')
                this.linkedCalendars = options.linkedCalendars;

            //if no start/end dates set, check if an input element contains initial values
            if (typeof options.startDate == 'undefined' && typeof options.endDate == 'undefined') {
                if ($(this.element).is('input[type=text]')) {
                    var val = $(this.element).val();
                    var split = val.split(this.separator);
                    var start, end;
                    if (split.length == 2) {
                        start = moment(split[0], this.format);
                        end = moment(split[1], this.format);
                    } else if (this.singleDatePicker) {
                        start = moment(val, this.format);
                        end = moment(val, this.format);
                    }
                    if (start != null && end != null) {
                        this.startDate = start;
                        this.endDate = end;
                    }
                }
            }

            if (typeof options.ranges == 'object') {
                for (var range in options.ranges) {

                    var start = moment(options.ranges[range][0]);
                    var end = moment(options.ranges[range][1]);

                    // If we have a min/max date set, bound this range
                    // to it, but only if it would otherwise fall
                    // outside of the min/max.
                    if (this.minDate && start.isBefore(this.minDate))
                        start = moment(this.minDate);

                    if (this.maxDate && end.isAfter(this.maxDate))
                        end = moment(this.maxDate);

                    // If the end of the range is before the minimum (if min is set) OR
                    // the start of the range is after the max (also if set) don't display this
                    // range option.
                    if ((this.minDate && end.isBefore(this.minDate)) || (this.maxDate && start.isAfter(this.maxDate))) {
                        continue;
                    }

                    this.ranges[range] = [start, end];
                }

                var list = '<ul>';
                for (var range in this.ranges) {
                    list += '<li>' + range + '</li>';
                }
                list += '<li>' + this.locale.customRangeLabel + '</li>';
                list += '</ul>';
                this.container.find('.ranges ul').remove();
                this.container.find('.ranges').prepend(list);
            }

            if (typeof callback == 'function') {
                this.cb = callback;
            }

            if (!this.timePicker) {
                this.startDate = this.startDate.startOf('day');
                this.endDate = this.endDate.startOf('day');
            }

            if (this.singleDatePicker) {
                this.opens = 'right';
                this.container.find('.calendar.right').show();
                this.container.find('.calendar.left').hide();
                this.container.find('.ranges').hide();
                if (!this.container.find('.calendar.right').hasClass('single'))
                    this.container.find('.calendar.right').addClass('single');
            } else {
                this.container.find('.calendar.right').removeClass('single');
                this.container.find('.ranges').show();
            }

            this.oldStartDate = this.startDate.clone();
            this.oldEndDate = this.endDate.clone();

            this.oldMinDate = this.minDate && this.minDate.clone();
            this.oldMaxDate = this.maxDate && this.maxDate.clone();

            this.leftCalendar = {
                month: moment([this.startDate.year(), this.startDate.month(), 1, this.startDate.hour(), this.startDate.minute()]),
                calendar: []
            };

            this.rightCalendar = {
                month: moment([this.endDate.year(), this.endDate.month(), 1, this.endDate.hour(), this.endDate.minute()]),
                calendar: []
            };

            if (this.opens == 'right') {
                //swap calendar positions
                var left = this.container.find('.calendar.left');
                var right = this.container.find('.calendar.right');
                left.removeClass('left').addClass('right');
                right.removeClass('right').addClass('left');
            }

            if (typeof options.ranges == 'undefined' && !this.singleDatePicker) {
                this.container.find('.calendar').show();
            }

            this.container.addClass('opens' + this.opens);

            this.updateView();
            this.updateCalendars();

        },

        setStartDate: function(startDate) {
            if (typeof startDate == 'string')
                this.startDate = moment(startDate, this.format);

            if (typeof startDate == 'object')
                this.startDate = moment(startDate);

            if (!this.timePicker)
                this.startDate = this.startDate.startOf('day');

            this.oldStartDate = this.startDate.clone();

            this.updateView();
            this.updateCalendars();
        },

        setEndDate: function(endDate) {
            if (typeof endDate == 'string')
                this.endDate = moment(endDate, this.format);

            if (typeof endDate == 'object')
                this.endDate = moment(endDate);

            if (!this.timePicker)
                this.endDate = this.endDate.startOf('day');

            this.oldEndDate = this.endDate.clone();

            this.updateView();
            this.updateCalendars();
        },

        setMinDate: function(minDate){
            if (typeof minDate == 'string')
                this.minDate = moment(minDate, this.format);

            if (typeof minDate == 'object')
                this.minDate = moment(minDate);

            if (!this.timePicker)
                this.minDate = this.minDate.startOf('day');

            this.oldMinDate = this.minDate.clone();

            this.updateView();
            this.updateCalendars();
        },

        setMaxDate: function(maxDate){
            if (typeof maxDate == 'string')
                this.maxDate = moment(maxDate, this.format);

            if (typeof maxDate == 'object')
                this.maxDate = moment(maxDate);

            if (!this.timePicker)
                this.maxDate = this.maxDate.startOf('day');

            this.oldMaxDate = this.maxDate.clone();

            this.updateView();
            this.updateCalendars();
        },

        mousedown: function (e) {
            e.stopPropagation();
        },

        updateView: function () {
            this.leftCalendar.month.month(this.startDate.month()).year(this.startDate.year());
            this.rightCalendar.month.month(this.endDate.month()).year(this.endDate.year());
            this.updateFormInputs();
        },

        updateFormInputs: function () {
            this.container.find('input[name=daterangepicker_start]').val(this.startDate.format(this.format));
            this.container.find('input[name=daterangepicker_end]').val(this.endDate.format(this.format));

            if (this.startDate.isSame(this.endDate) || this.startDate.isBefore(this.endDate)) {
                this.container.find('button.applyBtn').removeAttr('disabled');
            } else {
                // hack for single calendars
                if(this.parentEl.attr('id') != "task_calendar"){
                    this.container.find('button.applyBtn').attr('disabled', 'disabled');
                }
            }
        },

        updateFromControl: function () {
            if (!this.element.is('input')) return;
            if (!this.element.val().length) return;

            var dateString = this.element.val().split(this.separator);
            var start = moment(dateString[0], this.format);
            var end = moment(dateString[1], this.format);

            if (this.singleDatePicker) {
                start = moment(this.element.val(), this.format);
                end = start;
            }

            if (start == null || end == null) return;
            if (end.isBefore(start)) return;

            this.oldStartDate = this.startDate.clone();
            this.oldEndDate = this.endDate.clone();

            this.oldMinDate = this.minDate && this.minDate.clone();
            this.oldMaxDate = this.maxDate && this.maxDate.clone();

            this.startDate = start;
            this.endDate = end;

            if (!this.startDate.isSame(this.oldStartDate) || !this.endDate.isSame(this.oldEndDate))
                this.notify();

            this.updateCalendars();
        },

        notify: function () {
            this.updateView();
            this.cb(this.startDate, this.endDate);
        },

        move: function () {
            var parentOffset = { top: 0, left: 0 },
                containerTop,
                drops = this.drops;

            var parentRightEdge = $(window).width();
            if (!this.parentEl.is('body')) {
                parentOffset = {
                    top: this.parentEl.offset().top - this.parentEl.scrollTop(),
                    left: this.parentEl.offset().left - this.parentEl.scrollLeft()
                };
                parentRightEdge = this.parentEl[0].clientWidth + this.parentEl.offset().left;
            }

            switch (drops) {
            case 'auto':
                containerTop = this.element.offset().top + this.element.outerHeight() - parentOffset.top;
                if (containerTop + this.container.outerHeight() >= this.parentEl[0].scrollHeight) {
                    containerTop = this.element.offset().top - this.container.outerHeight() - parentOffset.top;
                    drops = 'up';
                }
                break;
            case 'up':
                containerTop = this.element.offset().top - this.container.outerHeight() - parentOffset.top;
                break;
            default:
                containerTop = this.element.offset().top + this.element.outerHeight() - parentOffset.top;
                break;
            }

            // Force the container to it's actual width
            this.container.css({
              top: 0,
              left: 0,
              right: 'auto'
            });
            var containerWidth = this.container.outerWidth();

            this.container.toggleClass('drop-up', drops == 'up');

            if (this.opens == 'left') {
                var containerRight = parentRightEdge - this.element.offset().left - this.element.outerWidth();
                if (containerWidth + containerRight > $(window).width()) {
                    this.container.css({
                        top: containerTop,
                        right: 'auto',
                        left: 9
                    });
                } else {
                    this.container.css({
                        top: containerTop,
                        right: containerRight,
                        left: 'auto'
                    });
                }
            } else if (this.opens == 'center') {
                var containerLeft = this.element.offset().left - parentOffset.left + this.element.outerWidth() / 2
                                        - containerWidth / 2;
                if (containerLeft < 0) {
                    this.container.css({
                        top: containerTop,
                        right: 'auto',
                        left: 9
                    });
                } else if (containerLeft + containerWidth > $(window).width()) {
                    this.container.css({
                        top: containerTop,
                        left: 'auto',
                        right: 0
                    });
                } else {
                    this.container.css({
                        top: containerTop,
                        left: containerLeft,
                        right: 'auto'
                    });
                }
            } else {
                var containerLeft = this.element.offset().left - parentOffset.left;
                if (containerLeft + containerWidth > $(window).width()) {
                    this.container.css({
                        top: containerTop,
                        left: 'auto',
                        right: 0
                    });
                } else {
                    this.container.css({
                        top: containerTop,
                        left: containerLeft,
                        right: 'auto'
                    });
                }
            }
        },

        show: function (e) {
            this.container.show();
            this.move();

            if (e) {
                e.stopPropagation();
                e.preventDefault();
            }

            $(document).on('mousedown', $.proxy(this.hide, this));
            this.element.trigger('show', this);
        },

        hide: function (e) {
            this.container.hide();
            this.element.show();
            if (!this.startDate.isSame(this.oldStartDate) || !this.endDate.isSame(this.oldEndDate))
                this.notify();

            this.oldStartDate = this.startDate.clone();
            this.oldEndDate = this.endDate.clone();

            this.oldMinDate = this.minDate && this.minDate.clone();
            this.oldMaxDate = this.maxDate && this.maxDate.clone();

            $(document).off('mousedown', this.hide);
            // this.element.trigger('hide', this);
            this.element.trigger('hideCalendar');
        },

        enterRange: function (e) {
            var label = e.target.innerHTML;
            if (label == this.locale.customRangeLabel) {
                this.updateView();
            } else {
                var dates = this.ranges[label];
                this.container.find('input[name=daterangepicker_start]').val(dates[0].format(this.format));
                this.container.find('input[name=daterangepicker_end]').val(dates[1].format(this.format));
            }
        },

        showCalendars: function() {
            this.container.find('.calendar').show();
            this.move();
        },

        updateInputText: function() {
            if (this.element.is('input') && !this.singleDatePicker) {
                var input_start_date = moment(this.startDate);
                var input_end_date = moment(this.endDate);
                if(window.hasUpdatedPlugins){
                    this.element.val(input_start_date.locale(this.displaylocale).format(this.format) + this.separator + input_end_date.locale(this.displaylocale).format(this.format));
                }else {
                    this.element.val(input_start_date.lang(this.displaylocale).format(this.format) + this.separator + input_end_date.lang(this.displaylocale).format(this.format));
                }
                this.element.trigger('change');
            } else if (this.element.is('input')) {
                this.element.val(this.startDate.format(this.format));
            }

        },

        clickRange: function (e) {
            var label = e.target.innerHTML;
            if (label == this.locale.customRangeLabel) {
                this.showCalendars();
            } else {
                var dates = this.ranges[label];

                this.startDate = dates[0];
                this.endDate = dates[1];

                if (!this.timePicker) {
                    this.startDate.startOf('day');
                    this.endDate.startOf('day');
                }

                this.leftCalendar.month.month(this.startDate.month()).year(this.startDate.year()).hour(this.startDate.hour()).minute(this.startDate.minute());
                this.rightCalendar.month.month(this.endDate.month()).year(this.endDate.year()).hour(this.endDate.hour()).minute(this.endDate.minute());
                this.updateCalendars();

                this.updateInputText();
                this.container.find('.calendar').hide();
                this.hide();
                this.element.trigger('apply', this);
            }
        },

        clickPrev: function (e) {
            var subtractParams = window.hasUpdatedPlugins ? [1, 'month'] : ['month', 1];
            var cal = $(e.target).parents('.calendar');
            if (cal.hasClass('left')) {
                this.leftCalendar.month.subtract.apply(this.leftCalendar.month,subtractParams);
                if (this.linkedCalendars)
                    this.rightCalendar.month.subtract.apply(this.rightCalendar.month,subtractParams);
            } else {
                this.rightCalendar.month.subtract.apply(this.rightCalendar.month,subtractParams);
            }
            this.updateCalendars();
        },

        clickNext: function (e) {
            var cal = $(e.target).parents('.calendar');
            if (cal.hasClass('left')) {
                this.leftCalendar.month.add('month', 1);
            } else {
                this.rightCalendar.month.add('month', 1);
                if (this.linkedCalendars)
                    this.leftCalendar.month.add(1, 'month');
            }
            this.updateCalendars();
        },

        enterDate: function (e) {

            var title = $(e.target).attr('data-title');
            var row = title.substr(1, 1);
            var col = title.substr(3, 1);
            var cal = $(e.target).parents('.calendar');

            if (cal.hasClass('left')) {
                this.container.find('input[name=daterangepicker_start]').val(this.leftCalendar.calendar[row][col].format(this.format));
            } else {
                this.container.find('input[name=daterangepicker_end]').val(this.rightCalendar.calendar[row][col].format(this.format));
            }

        },

        clickDate: function (e) {
            var title = $(e.target).attr('data-title');
            var row = title.substr(1, 1);
            var col = title.substr(3, 1);
            var cal = $(e.target).parents('.calendar');
            if (cal.hasClass('left')) {
                var startDate = this.leftCalendar.calendar[row][col];
                var endDate = this.endDate;
                if (typeof this.dateLimit == 'object') {
                    var maxDate = moment(startDate).add(this.dateLimit).startOf('day');
                    if (endDate.isAfter(maxDate)) {
                        endDate = maxDate;
                    }
                }
            } else {
                var startDate = this.startDate;
                var endDate = this.rightCalendar.calendar[row][col];
                if (typeof this.dateLimit == 'object') {
                    var minDate = moment(endDate).subtract(this.dateLimit).startOf('day');
                    if (startDate.isBefore(minDate)) {
                        startDate = minDate;
                    }
                }
            }
            if (this.singleDatePicker && cal.hasClass('left')) {
                endDate = startDate;
            } else if (this.singleDatePicker && cal.hasClass('right')) {
                startDate = endDate;
            }
            cal.find('td').removeClass('active');
            if (startDate.isSame(endDate) || startDate.isBefore(endDate)) {
                $(e.target).addClass('active');
                this.startDate = startDate;
                this.endDate = endDate;
            } else if (startDate.isAfter(endDate)) {
                $(e.target).addClass('active');
                this.startDate = startDate;
                this.endDate = moment(startDate).add('day', 1).startOf('day');
            }
            this.leftCalendar.month.month(this.startDate.month()).year(this.startDate.year());
            this.rightCalendar.month.month(this.endDate.month()).year(this.endDate.year());
            this.updateCalendars();
            if (this.singleDatePicker)
                this.clickApply();
            else{
                this.updateInputText();
            }
            this.element.trigger('clickdate',this)
        },

        clickApply: function (e) {
            if(e && this.parentEl.hasClass('task_itil_calendar') && jQuery(e.target).hasClass('applyBtn')){
              this.hide();
              this.element.trigger('apply', this);
              return true;
            }

            if(this.parentEl.hasClass('task_itil_calendar')){
              return true;
            }

            this.updateInputText();
            this.hide();
            this.element.show();
            this.element.trigger('apply', this);
        },

        clickCancel: function (e) {
            this.startDate = this.oldStartDate;
            this.endDate = this.oldEndDate;

            this.minDate = this.oldMinDate;
            this.maxDate = this.oldMaxDate;

            this.updateView();
            this.updateCalendars();
            this.hide();
            this.element.show();
            this.element.trigger('cancel', this);
        },

        updateMonthYear: function (e) {
            var $target = $(e.target);
            var cal = $target.closest('.calendar');
            var isLeft = cal.hasClass('left');
            var $monthSelect = cal.find('.monthselect');
            var $yearSelect = cal.find('.yearselect');
            var monthRaw = $monthSelect.val();
            var yearRaw = $yearSelect.val();
            var month = parseInt(monthRaw, 10);
            var year = parseInt(yearRaw, 10);
            if (isNaN(month) && $target.hasClass('monthselect')) {
                month = parseInt($target.val(), 10);
            }
            if (isNaN(year) && $target.hasClass('yearselect')) {
                year = parseInt($target.val(), 10);
            }
            if (isNaN(month)) {
                month = isLeft ? this.leftCalendar.month.month() : this.rightCalendar.month.month();
            }
            if (isNaN(year)) {
                year = isLeft ? this.leftCalendar.month.year() : this.rightCalendar.month.year();
            }
            if (isLeft) {
                this.leftCalendar.month.month(month).year(year);
                if (this.linkedCalendars)
                    this.rightCalendar.month = this.leftCalendar.month.clone().add(1, 'month');
            } else {
                this.rightCalendar.month.month(month).year(year);
                if (this.linkedCalendars)
                    this.leftCalendar.month = this.rightCalendar.month.clone().subtract(1, 'month');
            }
            this.updateCalendars();
        },

        updateTime: function(e) {

            var isLeft = $(e.target).closest('.calendar').hasClass('left');
            var cal = this.container.find('.calendar.left');
            if (!isLeft)
                cal = this.container.find('.calendar.right');

            var hour = parseInt(cal.find('.hourselect').val());
            var minute = parseInt(cal.find('.minuteselect').val());

            if (this.timePicker12Hour) {
                var ampm = cal.find('.ampmselect').val();
                if (ampm == 'PM' && hour < 12)
                    hour += 12;
                if (ampm == 'AM' && hour == 12)
                    hour = 0;
            }

            if (isLeft) {
                var start = this.startDate.clone();
                start.hour(hour);
                start.minute(minute);
                this.startDate = start;
                this.leftCalendar.month.hour(hour).minute(minute);
            } else {
                var end = this.endDate.clone();
                end.hour(hour);
                end.minute(minute);
                this.endDate = end;
                this.rightCalendar.month.hour(hour).minute(minute);
            }

            this.updateCalendars();

        },

      updateCalendars: function () {
            this.leftCalendar.calendar = this.buildCalendar(this.leftCalendar.month.month(), this.leftCalendar.month.year(), this.leftCalendar.month.hour(), this.leftCalendar.month.minute(), 'left');
            this.rightCalendar.calendar = this.buildCalendar(this.rightCalendar.month.month(), this.rightCalendar.month.year(), this.rightCalendar.month.hour(), this.rightCalendar.month.minute(), 'right');
            this.container.find('.calendar.left').html(this.renderCalendar(this.leftCalendar.calendar, this.startDate, this.minDate, this.maxDate, 'left'));
            var minDateForEnd = (this.chosenLabel || this.oldStartDate) ? this.startDate : false;
            this.container.find('.calendar.right').html(this.renderCalendar(this.rightCalendar.calendar, this.endDate, minDateForEnd, this.maxDate, 'right'));
            this.container.find('.ranges li').removeClass('active');
            this.container.find('.calendar.left tbody td').prop("title","From");
            this.container.find('.calendar.right tbody td').prop("title","To");
            var customRange = true;
            var i = 0;
            for (var range in this.ranges) {
                if (this.timePicker) {
                    if (this.startDate.isSame(this.ranges[range][0]) && this.endDate.isSame(this.ranges[range][1])) {
                        customRange = false;
                        this.container.find('.ranges li:eq(' + i + ')').addClass('active');
                    }
                } else {
                    if (this.startDate.format('YYYY-MM-DD') == this.ranges[range][0].format('YYYY-MM-DD') && this.endDate.format('YYYY-MM-DD') == this.ranges[range][1].format('YYYY-MM-DD')) {
                        customRange = false;
                        this.container.find('.ranges li:eq(' + i + ')').addClass('active');
                    }
                }
                i++;
            }
            if (customRange)
                this.container.find('.ranges li:last').addClass('active');

            var self = this;
            function initSelect2Dropdowns() {
              // Month select
              self.container.find('select.monthselect').each(function() {
                if ($(this).data('select2')) {
                  $(this).select2('destroy');
                }
                $(this).select2({
                  minimumResultsForSearch: -1,
                  dropdownCssClass: 'select2--datepicker',
                  formatNoMatches: function() {
                    return I18n.t('js_translations.select2.no_matches');
                  }
                });
              });
              // Year select
              self.container.find('select.yearselect').each(function() {
                if ($(this).data('select2')) {
                  $(this).select2('destroy');
                }
                $(this).select2({
                  dropdownCssClass: 'select2-no-icon select2--datepicker',
                  minimumResultsForSearch: -1,
                  formatNoMatches: function() {
                    return I18n.t('js_translations.select2.no_matches');
                  }
                });
              });
            }
            if (window.requestAnimationFrame) {
              requestAnimationFrame(initSelect2Dropdowns);
            } else {
              setTimeout(initSelect2Dropdowns, 50);
            }
        },

        buildCalendar: function (month, year, hour, minute, side) {
            var subtractParams = window.hasUpdatedPlugins ? [1, 'month'] : ['month', 1];

            var firstDay = moment([year, month, 1]);
            var lastMonth = moment(firstDay).subtract.apply(moment(firstDay), subtractParams).month();
            var lastYear = moment(firstDay).subtract.apply(moment(firstDay) ,subtractParams).year();

            var daysInLastMonth = moment([lastYear, lastMonth]).daysInMonth();

            var dayOfWeek = firstDay.day();

            //initialize a 6 rows x 7 columns array for the calendar
            var calendar = [];
            for (var i = 0; i < 6; i++) {
                calendar[i] = [];
            }

            //populate the calendar with date objects
            var startDay = daysInLastMonth - dayOfWeek + this.locale.firstDay + 1;
            if (startDay > daysInLastMonth)
                startDay -= 7;

            if (dayOfWeek == this.locale.firstDay)
                startDay = daysInLastMonth - 6;

            var curDate = moment([lastYear, lastMonth, startDay, 12, minute]);
            for (var i = 0, col = 0, row = 0; i < 42; i++, col++, curDate = moment(curDate).add('hour', 24)) {
                if (i > 0 && col % 7 == 0) {
                    col = 0;
                    row++;
                }
                calendar[row][col] = curDate.clone().hour(hour);
                curDate.hour(12);
            }

            return calendar;

        },

        renderDropdowns: function (selected, minDate, maxDate) {
            var currentMonth = selected.month();
            var currentYear = selected.year();
            var minYear = minDate ? minDate.year() : currentYear - 50;
            var maxYear = maxDate ? maxDate.year() : currentYear + 5;
            var monthHtml = '<select class="monthselect select2 dropdown">';
            for (var m = 0; m < 12; m++) {
                monthHtml += "<option value='" + m + "'" +
                    (m === currentMonth ? " selected='selected'" : "") +
                    ">" + this.locale.monthNames[m] + "</option>";
            }
            monthHtml += "</select>";

            var yearHtml = '<select class="yearselect select2 dropdown">';
            for (var y = minYear; y <= maxYear; y++) {
                var disabled = false;
                if (minDate && y < minDate.year()) disabled = true;
                if (maxDate && y > maxDate.year()) disabled = true;
                yearHtml += '<option value="' + y + '"' +
                    (y === currentYear ? ' selected="selected"' : '') +
                    (disabled ? ' disabled="disabled"' : '') +
                    '>' + y + '</option>';
            }
            yearHtml += '</select>';
            return monthHtml + yearHtml;
        },

        renderCalendar: function (calendar, selected, minDate, maxDate, side) {
            var displayMonth = (side === 'left' ? this.leftCalendar.month : this.rightCalendar.month);
            var html = '<div class="calendar-date">';
            html += '<table class="table-condensed">';
            html += '<thead>';
            html += '<tr>';
            if (this.showWeekNumbers)
                html += '<th></th>';
            if ((!minDate || minDate.isBefore(calendar[1][1])) && (!this.linkedCalendars || side == 'left')) {
                html += '<th class="prev available"><i class="fa fa-arrow-left ficon-arrow-left-3 glyphicon glyphicon-arrow-left"></i></th>';
            } else {
                html += '<th></th>';
            }
            var dateHtml = this.locale.monthNames[displayMonth.month()] + displayMonth.format(" YYYY");
            if (this.showDropdowns) {
                dateHtml = this.renderDropdowns(displayMonth, minDate, maxDate);
            }
            html += '<th colspan="5" style="width: auto">' + dateHtml + '</th>';
            if ((!maxDate || maxDate.isAfter(calendar[1][1])) && (!this.linkedCalendars || side == 'right' || this.singleDatePicker)) {
                html += '<th class="next available"><i class="fa fa-arrow-right ficon-arrow-right-3 glyphicon glyphicon-arrow-right"></i></th>';
            } else {
                html += '<th></th>';
            }
            html += '</tr>';
            html += '<tr>';
            if (this.showWeekNumbers)
                html += '<th class="week">' + this.locale.weekLabel + '</th>';
            $.each(this.locale.daysOfWeek, function (index, dayOfWeek) {
                html += '<th>' + dayOfWeek + '</th>';
            });
            html += '</tr>';
            html += '</thead>';
            html += '<tbody>';
            for (var row = 0; row < 6; row++) {
                html += '<tr>';
                if (this.showWeekNumbers)
                    html += '<td class="week">' + calendar[row][0].week() + '</td>';
                for (var col = 0; col < 7; col++) {
                    var cname = 'available ';
                    cname += (calendar[row][col].month() == displayMonth.month()) ? '' : 'off';
                    if ((minDate && calendar[row][col].isBefore(minDate)) || (maxDate && calendar[row][col].isAfter(maxDate))) {
                        cname = ' off disabled ';
                    } else if (calendar[row][col].format('YYYY-MM-DD') == selected.format('YYYY-MM-DD')) {
                        cname += ' active ';
                        if (calendar[row][col].format('YYYY-MM-DD') == this.startDate.format('YYYY-MM-DD')) {
                            cname += ' start-date ';
                        }
                        if (calendar[row][col].format('YYYY-MM-DD') == this.endDate.format('YYYY-MM-DD')) {
                            cname += ' end-date ';
                        }
                    } else if (calendar[row][col] >= this.startDate && calendar[row][col] <= this.endDate) {
                        cname += ' in-range ';
                        if (calendar[row][col].isSame(this.startDate)) { cname += ' start-date '; }
                        if (calendar[row][col].isSame(this.endDate)) { cname += ' end-date '; }
                    }
                    var title = 'r' + row + 'c' + col;
                    html += '<td class="' + cname.replace(/\s+/g, ' ').replace(/^\s?(.*?)\s?$/, '$1') + '" data-title="' + title + '">' + calendar[row][col].date() + '</td>';
                }
                html += '</tr>';
            }
            html += '</tbody>';
            html += '</table>';
            html += '</div>';
            if (this.timePicker) {
                html += '<div class="calendar-time">';
                html += '<select class="hourselect">';
                var start = 0;
                var end = 23;
                var selected_hour = selected.hour();
                if (this.timePicker12Hour) {
                    start = 1;
                    end = 12;
                    if (selected_hour >= 12)
                        selected_hour -= 12;
                    if (selected_hour == 0)
                        selected_hour = 12;
                }
                for (var i = start; i <= end; i++) {
                    if (i == selected_hour) {
                        html += '<option value="' + i + '" selected="selected">' + i + '</option>';
                    } else {
                        html += '<option value="' + i + '">' + i + '</option>';
                    }
                }
                html += '</select> : ';
                html += '<select class="minuteselect">';
                for (var i = 0; i < 60; i += this.timePickerIncrement) {
                    var num = i;
                    if (num < 10)
                        num = '0' + num;
                    if (i == selected.minute()) {
                        html += '<option value="' + i + '" selected="selected">' + num + '</option>';
                    } else {
                        html += '<option value="' + i + '">' + num + '</option>';
                    }
                }
                html += '</select> ';
                if (this.timePicker12Hour) {
                    html += '<select class="ampmselect">';
                    if (selected.hour() >= 12) {
                        html += '<option value="AM">AM</option><option value="PM" selected="selected">PM</option>';
                    } else {
                        html += '<option value="AM" selected="selected">AM</option><option value="PM">PM</option>';
                    }
                    html += '</select>';
                }
                html += '</div>';
            }
            return html;
        },

        remove: function() {

            this.container.remove();
            this.element.off('.daterangepicker');
            this.element.removeData('bootstrapdaterangepicker');

        }

    };

    $.fn.bootstrapDaterangepicker = function (options, cb) {
        this.each(function () {
            var el = $(this);
            if (el.data('bootstrapdaterangepicker'))
                el.data('bootstrapdaterangepicker').remove();
            el.data('bootstrapdaterangepicker', new BootstrapDateRangePicker(el, options, cb));
        });
        return this;
    };

}(window.jQuery);
