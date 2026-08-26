var ItilSchedule = {};
var ScheduleModes={
    oneTime:'once',
    repeat:'repeat'
}
var MonthlyScheduleModes={
    specific_week:'specific_week',
    specific_day:'specific_day'
}
var SHORT_MONTHS = ["april", "june", "september", "november"];
var FEBRUARY = "february";
var FEBRUARY_REJECT_DAYS = [30, 31];
var SHORT_MONTH_REJECT_DAY = 31;
const PLANNED_EFFORT_REGEX = /^(([0-9]\d*(\.\d+)?)|([0-9]\d*[h]\s[0-9]\d*[m])|([0-9]\d*(\.\d+)?[h])|[0-9]\d*[m]|(^$))$/;

 //Form submit handling - remove unnecessary values sent to server
ItilSchedule.handleSelectedEndsOnVal= function(){
   var endsOnVal = jQuery('#schedule_end').val();
   if(parseInt(endsOnVal) ==  1){
            jQuery('#itil_schedule_period_attributes_max_no_of_occurrences').val(""); 
   }
   else if(parseInt(endsOnVal == 2)){
      jQuery('#itil_schedule_period_attributes_schedule_ends_on').val("");
      jQuery('#itil_schedule_period_attributes_max_no_of_occurrences').val("");
   }
   else{
      jQuery('#itil_schedule_period_attributes_schedule_ends_on').val("");
   }
};

ItilSchedule.isTodaySelected = function(selectedDate, todayDate){
   return selectedDate == todayDate;
};

ItilSchedule.isTimeValid = function(todayDate, hourSelector, minSelector){
  try
  {
    var selectedDate = account_date_to_default(jQuery(ItilSchedule.FormElements.startDate).val())
    var hr = parseInt(jQuery(hourSelector || '#hour').val());
    var mins = parseInt(jQuery(minSelector || "#min").val());
    if(ItilSchedule.isTodaySelected(selectedDate, todayDate) )
    {
      current_time = new Date();
      current_time.setHours(hr)
      current_time.setMinutes(mins);
      one_hour_from_now = (new Date()).getTime() + 3600000;
      if(current_time.getTime() <= one_hour_from_now)
        return false;        
    }
    return true;
  }
  catch(ex) { return false; }
};


ItilSchedule.AttachTimeEntry = function(timeSelector,hourSelector,minSelector){
  jQuery(timeSelector).timeEntry({
        spinnerSize: [15, 18, 0],
        spinnerIncDecOnly: true,
        //To set time in form from time entered via plugin
        beforeSetTime: function(oldTime, newTime, minTime, maxTime){
            var hr = newTime.getHours() <10?"0"+newTime.getHours(): newTime.getHours();
            var min = newTime.getMinutes() < 10?"0"+newTime.getMinutes(): newTime.getMinutes();
            jQuery(hourSelector).val(hr);
            jQuery(minSelector).val(min);
            return newTime;
        }
  });

  // set the time value
  var hourVal = jQuery(hourSelector).val();
  var minVal = jQuery(minSelector).val();
  if( hourVal !== "" && minVal !== "") {
    jQuery(timeSelector).timeEntry('setTime', hourVal + ':' + minVal);
  }
};

ItilSchedule.AttachOnMonthChangeRelative = function(dateArray) {
  jQuery(ItilSchedule.FormElements.months).on("change", function() {
    ItilSchedule.resetDateOptions(dateArray);
  });
};

ItilSchedule.resetDateOptions = function(dateArray, reset) {
  var selectedMonths = jQuery(ItilSchedule.FormElements.months).val() || [],
    dateElement = jQuery(ItilSchedule.FormElements.onDate), rejectDays = [],
    selectedDate = parseInt(dateElement.val(), 10);

  if(!reset) {
    if(selectedMonths.indexOf(FEBRUARY) > -1) {
        rejectDays=rejectDays.concat(FEBRUARY_REJECT_DAYS);
    } else {
      for(var i = 0; i < selectedMonths.length; i++) {
        if(jQuery.inArray(selectedMonths[i], SHORT_MONTHS) !== -1) {
            rejectDays.push(SHORT_MONTH_REJECT_DAY);
            break;
        }
      }
    }
  }
  dateElement.find("option").remove();
  var rejectDaysLen = rejectDays.length;
  dateArray.each(function(item){
    if(rejectDaysLen === 0 || rejectDays.indexOf(item[1]) == -1) {
      dateElement.append(jQuery("<option>").val(item[1]).text(item[0]));
    }
  });
  if(rejectDays.indexOf(selectedDate) != -1) {
    dateElement.select2("val", "");
  } else {
    dateElement.select2("val", selectedDate);
  }
};

ItilSchedule.AddOneTimeValidation = function(todayDate){
    jQuery.validator.addMethod("schedule_time", function(value, element) {
      var toggleOption = jQuery('input[name="toggle-option"]:checked').val();
        if (toggleOption === "repeat") {
          return ItilSchedule.isTimeValid(todayDate);
        } else {
          return true
        }
    }, I18n.t('js_translations.schedule.scheduled_time_validation_fail'));
    
    jQuery.validator.addMethod("schedule_start_time", function(value, element) {
      return  ItilSchedule.isTimeValid(todayDate, ItilSchedule.FormElements.startHour, ItilSchedule.FormElements.startMin)
    }, I18n.t('js_translations.schedule.scheduled_time_validation_fail'));
};

ItilSchedule.FormElements={
    startDate:'#itil_schedule_period_attributes_schedule_data_start_date',
    startDateSel:'#itil_schedule_period_attributes_schedule_data_start_date_sel',
    repeatStartDate: '#repeat-start-date',
    scheduleMode:'#itil_schedule_period_attributes_schedule_data_schedule_mode',
    oneTimeScheduleDate: '#itil_schedule_period_attributes_schedule_data_one_time_schedule_date',
    days:'#itil_schedule_period_attributes_schedule_data_days',
    months:'#itil_schedule_period_attributes_schedule_data_months',
    schedule_end_on: '#itil_schedule_period_attributes_schedule_ends_on',
    scheduleEndOnSel: '#schedule_ends_on_sel',
    maxOccurrence: '#itil_schedule_period_attributes_max_no_of_occurrences',
    repeatMonthWeek: '#itil_schedule_period_attributes_schedule_data_repeat_monthly_week',
    repeatMonthDay: '#itil_schedule_period_attributes_schedule_data_repeat_monthly_day',
    onDate: '#itil_schedule_period_attributes_schedule_data_on_date',
    monthlyScheduleType: '#itil_schedule_period_attributes_schedule_data_monthly_schedule_type',
    specificWeekPanel: '#specific-week-panel',
    specificDayPanel: '#specific-day-panel',
    effectiveDatePanel: '#effective-date-panel',
    monthScheduleTypePanel: '#month-schedule-type-panel',
    startTime: "#start_time",
    startHour: "#start_hour",
    startMin: "#start_min",
    frequencyId:'#frequency',
    scheduleModeId:'#schedule_mode',
    oneTimeScheduleId:  '#one_time_schedule_date',
    frequencyValue:'#frequency_value',
    relativeScheduleDiv: '#relative-schedule-repeat-div',
    everyId:'#every',
    scheduleEndId: '#schedule_end',
    relativeMonthsId:'#relative-months',
    monthRepeatSelector: '#month-repeat-selector',
    weekDaySelector: '#week-day-selector',
    mockTime:'#mocktime',
    hour: '#hour',
    min: '#min',
    maxOccurrenceId:"#max_occurrence",
    daysArray:"input[name='itil_schedule[period_attributes][schedule_data][days][]']",
    plannedStartDateDate: '#itil_schedule_handler_attributes_handler_data_helpdesk_ticket_planned_start_date_date',
    plannedEndDateDate: '#itil_schedule_handler_attributes_handler_data_helpdesk_ticket_planned_end_date_date',
    plannedStartDateTime: '#itil_schedule_handler_attributes_handler_data_helpdesk_ticket_planned_start_date_time',
    plannedEndDateTime: '#itil_schedule_handler_attributes_handler_data_helpdesk_ticket_planned_end_date_time',
    plannedEffort: '#itil_schedule_handler_attributes_handler_data_helpdesk_ticket_planned_effort',
    workspaceId: '#helpdesk_ticket_workspace_id'
}
ItilSchedule.RelativeScheduleBindFormSubmit = function (todayDate, nextDate) {
  jQuery('#newSchedule, #EditSchedule, .clone-schedule-form').submit(function (event) {
      var frequency = Number(jQuery(ItilSchedule.FormElements.frequencyId).val());
      var scheduleMode = jQuery(ItilSchedule.FormElements.scheduleModeId).val();

      var idsToEmpty = [
          ItilSchedule.FormElements.scheduleMode,
      ];
      var idsToRemove = [
          ItilSchedule.FormElements.scheduleModeId
      ];

      if (scheduleMode == ScheduleModes.oneTime) {
          frequency = 3;
          jQuery(ItilSchedule.FormElements.frequencyValue).val(frequency);
          jQuery(ItilSchedule.FormElements.oneTimeScheduleId).val(jQuery(ItilSchedule.FormElements.startDate).val())
          jQuery(ItilSchedule.FormElements.mockTime).val(jQuery(ItilSchedule.FormElements.startTime).val());
          jQuery(ItilSchedule.FormElements.hour).val(jQuery(ItilSchedule.FormElements.startHour).val());
          jQuery(ItilSchedule.FormElements.min).val(jQuery(ItilSchedule.FormElements.startMin).val());

          idsToRemove.push(
            ItilSchedule.FormElements.frequencyId, ItilSchedule.FormElements.repeatMonthWeek,
            ItilSchedule.FormElements.repeatMonthDay, ItilSchedule.FormElements.onDate,
            ItilSchedule.FormElements.monthlyScheduleType, ItilSchedule.FormElements.everyId,
            ItilSchedule.FormElements.days, ItilSchedule.FormElements.months,ItilSchedule.FormElements.maxOccurrence,
            ItilSchedule.FormElements.scheduleEndId, ItilSchedule.FormElements.schedule_end_on,ItilSchedule.FormElements.daysArray,
            ItilSchedule.FormElements.repeatStartDate
          );

      } else {

        jQuery(ItilSchedule.FormElements.startDate).val(jQuery(ItilSchedule.FormElements.repeatStartDate).val());

        if(frequency !== 1) {
          idsToRemove.push(ItilSchedule.FormElements.repeatMonthWeek, ItilSchedule.FormElements.repeatMonthDay,
           ItilSchedule.FormElements.monthlyScheduleType);
        } else {
          if(jQuery(ItilSchedule.FormElements.monthlyScheduleType).val() === MonthlyScheduleModes.specific_day) {
            idsToRemove.push(ItilSchedule.FormElements.repeatMonthWeek, ItilSchedule.FormElements.repeatMonthDay);
          }
        }
        if (frequency == 2) {
          var selectedDays = [];
          jQuery('.day-checkbox:checked').each(function() {
              selectedDays.push(jQuery(this).val());
          });
          if(selectedDays.length==0){
              jQuery('#week-day-error').show()
              event.preventDefault();
              return ;
          }
        }else{
          idsToRemove.push(ItilSchedule.FormElements.days,ItilSchedule.FormElements.daysArray);
        }
        if(frequency !== 6) {
          idsToRemove.push(ItilSchedule.FormElements.months);
        }
        if(frequency !== 6 && (frequency !== 1 ? true : frequency == 1 && jQuery(ItilSchedule.FormElements.monthlyScheduleType).val() !== MonthlyScheduleModes.specific_day)) {
          idsToRemove.push(ItilSchedule.FormElements.onDate);
        }

        idsToRemove.push(ItilSchedule.FormElements.frequencyValue, ItilSchedule.FormElements.oneTimeScheduleDate, 
          ItilSchedule.FormElements.oneTimeScheduleId,  ItilSchedule.FormElements.startTime, 
          ItilSchedule.FormElements.startHour, ItilSchedule.FormElements.startMin
        );
      }

      ItilSchedule.handleSelectedEndsOnVal();

    if (jQuery(this).valid()) {

      jQuery(this).find("input[type='submit']").attr('disabled', true);
        if (frequency == 3) {
            idsToRemove.push(ItilSchedule.FormElements.startHour,ItilSchedule.FormElements.startMin,ItilSchedule.FormElements.start_time);
        }

        // Convert WLM date fields to ISO format before submission
        if (jQuery(ItilSchedule.FormElements.plannedStartDateDate).length) {
          var startDateValue = jQuery(ItilSchedule.FormElements.plannedStartDateDate).val();
          if (startDateValue) {
              jQuery(ItilSchedule.FormElements.plannedStartDateDate).val(ItilSchedule.convertDateToISO(startDateValue));
          }
        }
        if (jQuery(ItilSchedule.FormElements.plannedEndDateDate).length) {
            var endDateValue = jQuery(ItilSchedule.FormElements.plannedEndDateDate).val();
            if (endDateValue) {
                jQuery(ItilSchedule.FormElements.plannedEndDateDate).val(ItilSchedule.convertDateToISO(endDateValue));
            }
        }

        idsToEmpty.forEach(function (id) {
            if (jQuery(id).is('select')) {
                jQuery(id).select2('val', '');
            } else {
                jQuery(id).val('');
            }

        });

        idsToRemove.forEach(function(id) {
            jQuery(id).remove();
        });
        return true;
    } else {
        event.preventDefault();
    }
  });
};
ItilSchedule.attachRelativeScheduleModeChange = function () {
    jQuery('#repeat').change(function () {

        jQuery(ItilSchedule.FormElements.scheduleModeId).val('repeat');
        jQuery(ItilSchedule.FormElements.relativeScheduleDiv).show();
        jQuery(ItilSchedule.FormElements.frequencyId).change();
        jQuery(ItilSchedule.FormElements.mockTime).removeClass('schedule_time error')
        jQuery(ItilSchedule.FormElements.startTime).removeClass('schedule_start_time error required');
        jQuery([ItilSchedule.FormElements.everyId, ItilSchedule.FormElements.scheduleEndOnSel].toString()).addClass('required');
        jQuery(["#mocktime-error","#start_time-error", ItilSchedule.FormElements.effectiveDatePanel].toString()).hide();

    });
    // Hide div when 'Create Once' is selected
    jQuery('#create-once').change(function () {
        jQuery(ItilSchedule.FormElements.relativeScheduleDiv).hide();
        jQuery(ItilSchedule.FormElements.scheduleModeId).val(ScheduleModes.oneTime);
        jQuery(ItilSchedule.FormElements.maxOccurrence).removeClass('required positive_number');
        jQuery(ItilSchedule.FormElements.startTime).addClass('schedule_start_time required');
        jQuery([ItilSchedule.FormElements.everyId,ItilSchedule.FormElements.scheduleEndOnSel, ItilSchedule.FormElements.months].toString()).removeClass('required');
        jQuery(ItilSchedule.FormElements.effectiveDatePanel).show();

    });
};
ItilSchedule.frequencyLimits = {
  4: { min: 1, max: 23 },
  5: { min: 1, max: 31 },
  2: { min: 1, max: 5 },
  1: { min: 1, max: 12 },
  6: { min: 1, max: 2 }
};

ItilSchedule.toggleMonthlyScheduleFields = function (selectedValue) {
    if (selectedValue === MonthlyScheduleModes.specific_week) {
      jQuery(ItilSchedule.FormElements.specificWeekPanel).show();
      jQuery(ItilSchedule.FormElements.specificDayPanel).hide();
    } else if (selectedValue === MonthlyScheduleModes.specific_day) {
      jQuery(ItilSchedule.FormElements.specificWeekPanel).hide();
      jQuery(ItilSchedule.FormElements.specificDayPanel).show();

    }
}
ItilSchedule.AttachFrequencyChangeRelative = function (
  todayDate,
  nextDate,
  oneTimeScheduleTime,
  isNewPage,
  dateArray
) {

  jQuery(ItilSchedule.FormElements.monthlyScheduleType).change(function (e) {
    ItilSchedule.toggleMonthlyScheduleFields(jQuery(this).val());
  });

  jQuery(ItilSchedule.FormElements.frequencyId).change(function () {

    var selectedFrequency = jQuery(ItilSchedule.FormElements.frequencyId).val();
    var scheduleMode = jQuery(ItilSchedule.FormElements.scheduleModeId).val();

    if (scheduleMode == ScheduleModes.oneTime) {
      jQuery(ItilSchedule.FormElements.relativeScheduleDiv).hide();
      jQuery(ItilSchedule.FormElements.effectiveDatePanel).show();
    } else {
      jQuery(ItilSchedule.FormElements.relativeScheduleDiv).show();
      jQuery(ItilSchedule.FormElements.startTime).removeClass('schedule_start_time required');
      jQuery(ItilSchedule.FormElements.effectiveDatePanel).hide();
      jQuery('#time-label').toggle(selectedFrequency == 2 || selectedFrequency == 5);
    }

    if (ItilSchedule.frequencyLimits[selectedFrequency]) {
      var everyField = jQuery('#every');
      var freqObj = ItilSchedule.frequencyLimits[selectedFrequency];
      everyField.attr('min', freqObj.min);
      everyField.attr('max', freqObj.max);

      // Adjust the value if it's outside the new limits
      var currentValue = parseInt(everyField.val(), 10);
      if (currentValue < freqObj.min) {
        everyField.val(freqObj.min);
      } else if (currentValue > freqObj.max) {
        everyField.val(freqObj.max);
      }
    }

    var scheduleEndVal = jQuery(ItilSchedule.FormElements.scheduleEndId).val();


    if (selectedFrequency == 1) {
        jQuery(ItilSchedule.FormElements.everyId).valid()
        ItilSchedule.showRelativeMonthAndHideMonthSelector()
        ItilSchedule.toggleMonthlyScheduleFields(jQuery(ItilSchedule.FormElements.monthlyScheduleType).val());
        jQuery(ItilSchedule.FormElements.monthScheduleTypePanel).show();
        ItilSchedule.resetDateOptions(dateArray, true);
    } else {
      jQuery(ItilSchedule.FormElements.relativeMonthsId).hide();
      jQuery(ItilSchedule.FormElements.monthRepeatSelector).hide();
    }
    if (selectedFrequency == 2) {

      jQuery(ItilSchedule.FormElements.weekDaySelector).show();
    } else {
      jQuery(ItilSchedule.FormElements.weekDaySelector).hide();
    }

    if (selectedFrequency == 3 || scheduleMode == ScheduleModes.oneTime) {
      jQuery(ItilSchedule.FormElements.maxOccurrence).removeClass(
        'required positive_number'
      );
    } else if (scheduleEndVal == 3) {
      jQuery(ItilSchedule.FormElements.maxOccurrence).addClass(
        'required positive_number'
      );
    }

    if(selectedFrequency == 6){
        ItilSchedule.showMonthSelectorHideAndRelativeMonth();
        jQuery([
          ItilSchedule.FormElements.monthScheduleTypePanel,
          ItilSchedule.FormElements.specificWeekPanel
        ].toString()).hide();
        jQuery([
          ItilSchedule.FormElements.monthRepeatSelector,
          ItilSchedule.FormElements.specificDayPanel
        ].toString()).show();
        ItilSchedule.resetDateOptions(dateArray);
    }else{
        jQuery(ItilSchedule.FormElements.months).removeClass('required');
    }

    if(selectedFrequency == 5 || selectedFrequency == 2){
        jQuery([ 
          ItilSchedule.FormElements.monthScheduleTypePanel,
          ItilSchedule.FormElements.specificDayPanel,
          ItilSchedule.FormElements.specificWeekPanel
        ].toString()).hide();
        jQuery(ItilSchedule.FormElements.monthRepeatSelector).show();
    }

    //Load initial time only during new case
    if (isNewPage && selectedFrequency == 3 && !ItilSchedule.isTimeValid(todayDate)) {
      //For onetime schedule, time should be one hour greater for today's date.
      var oneTimeSplitVal = oneTimeScheduleTime.split(':');
      jQuery('#hour').val(oneTimeSplitVal[0]);
      jQuery('#min').val(oneTimeSplitVal[1]);
      jQuery('#mocktime').val(oneTimeScheduleTime);

      if (oneTimeSplitVal[0] == '00') {
        /* If the time value for monthly, weekly frequency comes greater than 23, time value for once becomes 00, so date 
                has to be increased by one day */
        var date = jQuery(
            ItilSchedule.FormElements.oneTimeScheduleDate
        ).datepicker('getDate');
        date.setTime(date.getTime() + 1000 * 60 * 60 * 24);
        jQuery(ItilSchedule.FormElements.oneTimeScheduleDate).datepicker(
          'setDate',
          date
        );
      }
    }

  });
};

ItilSchedule.attachRelativeScheduleEndChange = function () {
  jQuery('input[name="end-schedule"]').on('change', function () {

    var selectedValue = Number(jQuery('input[name="end-schedule"]:checked').val());

    jQuery(ItilSchedule.FormElements.scheduleEndId).val(selectedValue).trigger('change');

    if (selectedValue == 3) {
      jQuery(ItilSchedule.FormElements.maxOccurrence).attr('disabled', false);
        jQuery(ItilSchedule.FormElements.maxOccurrence).addClass('required')
    } else {
      jQuery(ItilSchedule.FormElements.maxOccurrence).attr('disabled', true);
        jQuery(ItilSchedule.FormElements.maxOccurrence).removeClass('required')
        jQuery(ItilSchedule.FormElements.maxOccurrence).val('')
        jQuery(ItilSchedule.FormElements.maxOccurrence+'-error').hide()
    }
    if (selectedValue == 1) {
      jQuery(ItilSchedule.FormElements.scheduleEndOnSel).attr('disabled', false);
        jQuery(ItilSchedule.FormElements.scheduleEndOnSel).addClass('required')
    } else {
      jQuery(ItilSchedule.FormElements.scheduleEndOnSel).attr('disabled', true);
        jQuery(ItilSchedule.FormElements.scheduleEndOnSel).removeClass('required')
        jQuery(ItilSchedule.FormElements.scheduleEndOnSel).val('')
        jQuery(ItilSchedule.FormElements.schedule_end_on).val('')
        jQuery(ItilSchedule.FormElements.scheduleEndOnSel+'-error').hide()
    }
  });
};

ItilSchedule.invokeChanges = function (isNewPage) {
  if (!isNewPage) {
    jQuery([ItilSchedule.FormElements.frequencyId,ItilSchedule.FormElements.scheduleEndId].join(',')).change();
  }else{
    jQuery(ItilSchedule.FormElements.frequencyId).change();
    jQuery(ItilSchedule.FormElements.scheduleModeId).val(ScheduleModes.oneTime);
    jQuery(ItilSchedule.FormElements.scheduleEndId).change();
  }
};
ItilSchedule.showMonthSelectorHideAndRelativeMonth = function () {
    jQuery(ItilSchedule.FormElements.relativeMonthsId).show();
    jQuery(ItilSchedule.FormElements.months).addClass('required');
    jQuery(ItilSchedule.FormElements.monthRepeatSelector).hide();
};
ItilSchedule.showRelativeMonthAndHideMonthSelector = function () {
    jQuery(ItilSchedule.FormElements.relativeMonthsId).hide();
    jQuery(ItilSchedule.FormElements.monthRepeatSelector).show();
    jQuery(ItilSchedule.FormElements.months).removeClass('required');
};
ItilSchedule.attachRelativeScheduleEveryChange=function (){
    jQuery(ItilSchedule.FormElements.everyId).change(function (event) {
      ItilSchedule.ChangeFrequencyDropDownText()
    });
}

ItilSchedule.attachMonthSelectorListeners=function (){
    jQuery('#week-day').change(function(event) {

        if(event.target.checked){
            jQuery('#week-day-error').hide()
        }

    });
}

ItilSchedule.AttachDatePickersRelative = function(todayDate){
    var DATEPICKER_FORMAT = getDateFormat("form_datepicker");
    var calendarOptions = {
        'dateFormat': date_format,
        'autoclose': true,
        minDate : new Date(todayDate),
    };
    var startDatePicker = jQuery([ItilSchedule.FormElements.startDateSel, ItilSchedule.FormElements.repeatStartDate].toString());
    var endDatePicker = jQuery(ItilSchedule.FormElements.scheduleEndOnSel);

    startDatePicker.val(jQuery.datepicker.formatDate(date_format,  new Date(account_date_to_default(jQuery(ItilSchedule.FormElements.startDate).val()))));
    if(jQuery(ItilSchedule.FormElements.schedule_end_on).val()){
      endDatePicker.val(jQuery.datepicker.formatDate(date_format,  new Date(account_date_to_default(jQuery(ItilSchedule.FormElements.schedule_end_on).val()))));

    }
    startDatePicker.datepicker(calendarOptions).on("change", function () {
        var selectedDate = jQuery(this).datepicker("getDate");
        var formattedDate = jQuery.datepicker.formatDate(DATEPICKER_FORMAT, selectedDate);
        var target = '#'+this.id === ItilSchedule.FormElements.repeatStartDate ? 'startDateSel' : 'repeatStartDate';
        
        jQuery(ItilSchedule.FormElements[target]).datepicker("setDate", this.value);
        jQuery('#itil_schedule_period_attributes_schedule_data_start_date').val(formattedDate)
        var mockTime = jQuery("#mocktime");
        var timeError = mockTime.next(".error");
        if(!ItilSchedule.isTodaySelected(account_date_to_default(formattedDate), todayDate)){
            timeError.hide();
            mockTime.removeClass('error')
        }
        else if(!ItilSchedule.isTimeValid(todayDate)){
            timeError.show();
        }
    });

    endDatePicker.datepicker(calendarOptions).on("change", function () {
        var selectedDate = jQuery(this).datepicker("getDate");
        jQuery(ItilSchedule.FormElements.schedule_end_on).val( jQuery.datepicker.formatDate(DATEPICKER_FORMAT, selectedDate));
        jQuery(this).valid();
    })


};
ItilSchedule.getFrequencyDynamicText=function (everyVal,frequencyVal){
    var MAP={
        1: 'month',
        2: 'week',
        4:'hour',
        5: 'day',
        6: 'year'
    }
    return I18n.t(`js_translations.schedule.schedule_types.${everyVal>1?MAP[frequencyVal]+'s':MAP[frequencyVal]}`)
}
ItilSchedule.ChangeFrequencyDropDownText=function (){

    var everyVal=parseInt(jQuery(ItilSchedule.FormElements.everyId).val(),10);
    var frequencyVal=parseInt(jQuery(ItilSchedule.FormElements.frequencyId).val(),10);

    jQuery(ItilSchedule.FormElements.frequencyId).find("option").each(function() {
        var caseVal=jQuery(this).val();
        var newText=ItilSchedule.getFrequencyDynamicText(everyVal,caseVal)
        jQuery(this).text(newText)

    });
    var selectText=ItilSchedule.getFrequencyDynamicText(everyVal,frequencyVal);
    jQuery(ItilSchedule.FormElements.frequencyId).siblings(".select2-container").find(".select2-chosen").text(selectText);

}

ItilSchedule.AttachWLMFields = function (isWLMEnabled) {
  	jQuery(document).ready(function() {
		if (isWLMEnabled) {
			if(jQuery(ItilSchedule.FormElements.plannedStartDateDate).length && jQuery(ItilSchedule.FormElements.plannedEndDateDate).length) {
				datetime_pair_automation(ItilSchedule.FormElements.plannedStartDateDate, ItilSchedule.FormElements.plannedStartDateTime, ItilSchedule.FormElements.plannedEndDateDate, ItilSchedule.FormElements.plannedEndDateTime);
			}
			if (jQuery(ItilSchedule.FormElements.plannedEffort).length) {
				jQuery(ItilSchedule.FormElements.plannedEffort).attr('placeholder', I18n.t('js_translations.workload-management.effort_placeholder'));
			}
		}
  	});
    
    if (window.multiWorkspaceMode) {
      ItilUtil.redefineWsSelect2(ItilSchedule.FormElements.workspaceId);
    }
}

ItilSchedule.convertDateToISO = function(dateString) {
  if (!dateString) return dateString;
  try {
    // Parse the date using the current account date format and convert to ISO format
    var date = jQuery.datepicker.parseDate(getDateFormat('form_datepicker'), dateString);
    return jQuery.datepicker.formatDate('yy-mm-dd', date);
  } catch(e) {
    return dateString;
  }
}

ItilSchedule.init = function (
  isNewPage,
  todayDate,
  nextDate,
  ticketCustomLookup,
  dateArray,
  isWLMEnabled
) {
  var oneTimeScheduleTime = jQuery('#oneTimeScheduleTime').val();

  ItilSchedule.AttachTimeEntry(ItilSchedule.FormElements.startTime, ItilSchedule.FormElements.startHour, ItilSchedule.FormElements.startMin);

  if(isNewPage){
    //Adding class to support validation in one time schedule case
    jQuery(ItilSchedule.FormElements.scheduleModeId).val('once');
      jQuery(ItilSchedule.FormElements.frequencyValue).val(3);
  }

  ItilSchedule.AttachDatePickersRelative(todayDate);
  ItilSchedule.attachRelativeScheduleModeChange();
  ItilSchedule.AttachFrequencyChangeRelative(todayDate, nextDate, oneTimeScheduleTime, isNewPage, dateArray);
  ItilSchedule.attachRelativeScheduleEndChange();
  ItilSchedule.handleSelectedEndsOnVal();
  ItilSchedule.attachRelativeScheduleEveryChange();
  ItilSchedule.attachMonthSelectorListeners();
  ItilSchedule.ChangeFrequencyDropDownText();
  ItilSchedule.AddOneTimeValidation(todayDate);
  ItilSchedule.AttachOnMonthChangeRelative(dateArray);
  ItilSchedule.AttachTimeEntry('#mocktime','#hour','#min');
  ItilSchedule.invokeChanges(isNewPage);
  ItilSchedule.AttachWLMFields(isWLMEnabled);
  //Time validation removed for focusout
  jQuery('#mocktime').focusout(function (event) {
    event.stopPropagation();
  });

  //trigger dynamic section event
  handleDynamicSection(ticketCustomLookup);

};
