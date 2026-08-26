function showHideChangeDueByDialog(showHide) {
	var dueDateDialog = jQuery("#change-duedate-dialog-container #due-date-dialog");
	if(showHide){	
		jQuery("#change-duedate-dialog-container").show();
		dueDateDialog.fadeIn();
		dueDateDialog.position({
			of: jQuery( "#due-by-element-parent" ),
			my: "right top",
			at: "left top"
		});
		
		dueDateDialog.css({top: dueDateDialog.position().top + 210 });
		dueDateDialog.css({left: dueDateDialog.position().left + 295 });
	}else{
		dueDateDialog
			.fadeOut(300, function(){
				jQuery("#change-duedate-dialog-container").hide();
			});
	}
	jQuery( "#edit-due-by-time" ).removeClass("highlight-text");
}

(function($){
	$("#due-by-element-parent").on("add-date-picker", function() {
		$( "#due-date-picker" )
			.datepicker({
				defaultDate: new Date(change_details_data.due_by),
				showOtherMonths: true,
				selectOtherMonths: true,
				changeMonth: true,
				changeYear: true,
				onSelect: function(dateText, inst) {
					selectedDate = new Date(inst.selectedYear, inst.selectedMonth, inst.selectedDay);
					$("#due-date-value").html( selectedDate.toDateString() );
					CalcSelectedDateTime();
				}
			});
	});
	
	$("#due-by-element-parent").trigger('add-date-picker');

	$("#due-by-element-parent").on("change", "#due-date-options", function(){
			if(this.value == 'specific')
				toggleDateCalender(true);
			else
				toggleDateCalender(false);
		});
	
	$("#due-by-element-parent").on("change", "#due_by_hour, #due_by_minute, #due_by_am_pm", CalcSelectedDateTime)


	$("#due-by-element-parent").on("click","#set-date-time", function(){
			toggleDateCalender(true);
			$("#due-date-options").val("specific");
		});

	function toggleDateCalender(showOrHide){
		if(showOrHide){
			$("#due-date-button").hide();
			$("#due-date-calender").show();
		}
		else{
			$("#due-date-button").show();
			$("#due-date-calender").hide();
		}
	}

	$("#due-by-element-parent").on("click", "#change-edit-dueby-time", function(){
                showHideChangeDueByDialog(true);
                });
		
	$("#due-by-element-parent").on("click", "#due-date-overlay", function(){
		showHideChangeDueByDialog(false);
		});

	function CalcSelectedDateTime() {
		_date_time = $("#due-date-picker").datepicker("getDate"); 
		am_pm_val = $("#due_by_am_pm").val();
		hrs_val = parseInt($("#due_by_hour").val())
		
		if(current_user_time_format['default']){
			if(hrs_val == 12 && am_pm_val == "AM") hrs_val = 0
			else if(am_pm_val == "PM" && hrs_val != 12) hrs_val += 12
		}
		
		_date_time.setHours( hrs_val );
		_date_time.setMinutes( $("#due_by_minute").val() );
		
		if (change_details_data['created_on'] > _date_time){
			$("#calender-buttons").hide();
			$("#calender-info").removeClass('hide');
		}else{
			$("#calender-buttons").show();
			$("#calender-info").addClass('hide');
		}  
		return _date_time;         
	}

	$("#due-by-element-parent").on("submit", "#DueDateForm", function(){
		$("#calender-buttons").addClass("saving-items");
		var _date_time;
		var selectedDateOption = $( "#due-date-options" ).val()
		
		if(selectedDateOption === 'specific') {
			var dateFormat = 'YYYY-MM-DD[T]HH:mm:ss' + change_details_data.time_zone;
			_date_time = CalcSelectedDateTime();
			_date_time = moment(_date_time).format(dateFormat)
		}
		else {
			_date_time = change_details_data.due_date_options[selectedDateOption];
		}
		
		$("#due_by_date_time").val(_date_time);
		
		var payload = { due_by:  _date_time}
		
		privateApiAjax({
			type: "PUT",
			url: API_V2_PATH + "/changes/" + change_details_data.display_id,
			data: ItilUtil.jsonStringifyWrapper(payload),
			success: function () {
				showHideChangeDueByDialog(false);
				$("#calender-buttons").removeClass("saving-items");
				refreshStatusBox();
			},
			error: function(err) {
				var errorRes = JSON.parse(err.responseText) || {};
				var errorMsg = I18n.t('js_translations.common.something_went_wrong');
				if(errorRes.errors && errorRes.errors.length && errorRes.errors[0].message && errorRes.errors[0].field) {
					errorMsg = errorRes.errors[0].field + ': ' +  errorRes.errors[0].message
				}
				$("#calender-buttons").removeClass("saving-items");
				ItilUtil.showToastr(errorMsg, 'error');
			}
		});
		return false;
	});


})(jQuery);