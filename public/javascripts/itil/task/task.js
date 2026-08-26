
jQuery.fn.blink = function (count, fast) {
	var $this = $(this);
	
	count = count - 1 || 0;
	
	var a = 500;
	var b = 400;
	
	if(fast) {
		a = 200;
		b = 100;
	}
	
	$this.animate({opacity: .2}, a, function () {
		$this.animate({opacity: 1}, b, function () {
			if(count > 0) {
				$this.blink(count);
			}
		});
	});
};

/* Helpers */

function getHtmlDirection(){
	return jQuery("html").attr("dir");
}

function isTasksDashboard(){
	return window.location.pathname.indexOf('tasks/dashboard') > -1 || jQuery('body.itil_task_dashboard').length > 0;
}

function isDatePast(_date){
	return moment(_date).diff(moment(new Date())) < 0;
}

function createURL() {
	var url = "";
	if(arguments.length > 0) {
		_.each(arguments, function (argument) {
			if(argument !== "?") {
				url = url.concat("/", argument);
			} else {
				url += "?";
			}
		});
	}
	return url;
}

/* Close slide panel on ESC */
jQuery(document).on("keydown", function(e) {
	if((e.which || e.keyCode) === ItilUtil.KEYS.ESC && jQuery('.modal_task_container.active').length > 0) {
		jQuery('.modal_task_container #taskFlash').hide();
		(typeof(ganttView) !== "undefined") && ganttView.options.dependencyLinkData.dependencyUpdated && ganttView.updateGanttTaskFromModal("updateDependencies");//trigger gantt reload on dependency update
		jQuery("#ganttInteractionBlocker").hide();
		closeModal(function(){
			jQuery('.modal_task_container.active').removeClass('active');
		});
	}
});

/**
 * Load task details slide pane when clicked on tasks-tree item, dependency item
 */
jQuery(document).off('click', '#tasks-tree .task-list-item .middle-section, #tasks-tree .task-list-item .right-section, .dependencies_task').on('click', '#tasks-tree .task-list-item .middle-section, #tasks-tree .task-list-item .right-section, .dependencies_task', function (e) {
	e.preventDefault();
	var $this = jQuery(this);
	var $taskListItem = $this.parents('.task-list-item');
	var $target = $taskListItem.length === 0 ? $this : $taskListItem;
	
	var taskId = $target.data('task-id') || $target.data('taskid');
	var projectId = $target.data('project-id') || jQuery('.task_modal_header').data('pid');
	
	openTaskDetailSidePanel(projectId, taskId);
	
	return false;
});

function hideOtherDropdowns(hideEl) {
	var el = ["#task_modal_status_dropdown", "#tasks_fields_holder_taskowner", "#task-member-list-holder", "#tasks-dependencies_next", "#tasks-dependencies_prev", "#itil_task_groups", "#task_group_agents", ".daterangepicker", "#watchers_list"];
	_.each(el, function (el) {
		if(hideEl !== el) {
			jQuery(el).hide();
		}
	});
}

function closeModal(cb) {
	var slide_obj = (jQuery("html").attr("dir") === "rtl") ? {"left": "-600px"} : {"right": "-600px"};
	jQuery(".modal_task_container").animate(slide_obj, {
		duration: 500,
		start: function () {
            // Fixes the UI lag on panel close, caused by 'position:fixed' elements
            jQuery(this).find('.task_modal_header').css({'position':'relative'});
            jQuery(this).find('.total_modal_container .task-comment-box').css({'position':'relative'});
            jQuery('#modal_task_container').scrollTop(0); // fix for tabs scrolled to top scenario
            jQuery(this).find('.total_modal_container').css({'margin-top':'0px'});
            jQuery(this).find('.total_modal_container .back-navigation').css({'margin-top':'10px'});
		},
		complete: function () {
			jQuery(".total_modal_container").remove();
			jQuery("body").css('overflow', 'scroll');
			jQuery('#delete_task.modal').remove();
			jQuery(".modal_task_container").removeClass('active').trigger('slideclose');
			cb && cb();
		}
	});
}


function get_project_calendar_data(picker, el, server_year) {
	
	// for request payload
	var startDate = picker.startDate.format(getDateFormat('datetime_placeholder') + ' ' + current_user_time_format['moment']);
	var endDate = picker.endDate.format(getDateFormat('datetime_placeholder') + ' ' + current_user_time_format['moment']);
	
	// for displaying updated duration
	var formattedStartDate = picker.startDate.format(getDateFormat('filter_format'));
	var formattedEndDate = picker.endDate.format(getDateFormat('filter_format'));
	
	var currentStartYear = formattedStartDate.match(/\d{4}/); // current year from account date formatted start date string
	currentStartYear = currentStartYear && parseInt(currentStartYear[0]);
	
	var startDateWithoutYear = formattedStartDate.replace(/,\s\d{4}/, ''); // start date without year
	
	var currentEndYear = formattedEndDate.match(/\d{4}/); // current year from account date formatted end date string
	currentEndYear = currentEndYear && parseInt(currentEndYear[0]);
	
	var endDateWithoutYear = formattedEndDate.replace(/,\s\d{4}/, ''); // end date without year
	
	var isInCurrentYear = (currentStartYear === server_year) && (currentEndYear === server_year);
	
	// if current year, year part is not needed for display
	var parsed_start = (isInCurrentYear ? startDateWithoutYear : formattedStartDate) + picker.startDate.format(current_user_time_format['moment']);
	var parsed_end = (isInCurrentYear ? endDateWithoutYear : formattedEndDate) + picker.endDate.format(current_user_time_format['moment']);
	
	var cat_date = parsed_start + " - " + parsed_end;
	
	var $notifyTmpl = jQuery(el).find('.notify_template'),
			selectedNotifyBefore = $notifyTmpl.find('select.date_type option:selected').val(),
			selectedValue = parseInt($notifyTmpl.find('.timer_type .value_list').val() || '0'),
			selectedUnit = $notifyTmpl.find('.timer_type select.units_list option:selected').val();
	
	var notify_value = selectedValue + " " + selectedUnit;
	switch (parseInt(selectedNotifyBefore)) {
		case 0: // never
			notifyBeforeData = {
				'it_task[notify_before]': 0
			};
			break;
		case 1: // start date
			notifyBeforeData = {
				'it_task[notify_before]': selectedValue,
				'it_task[before_start]': '1',
				'it_task[time_unit]': selectedUnit
			};
			break;
		case 2: // end date
			notifyBeforeData = {
				'it_task[notify_before]': selectedValue,
				'it_task[before_start]': '',
				'it_task[time_unit]': selectedUnit
			};
			break;
	}
	
	var payload = {
		'it_task[start_date]': startDate,
		'it_task[due_date]': endDate,
		'it_task[contcat_date]': cat_date,
		'it_task[notify_value]': notify_value
	};
	
	var timepayload = {
		timerdata: {
			start: {
				hour: picker.startDate.format('hh'),
				min: picker.startDate.format('mm'),
				clock: picker.startDate.format('A')
			},
			end: {
				hour: picker.endDate.format('hh'),
				min: picker.endDate.format('mm'),
				clock: picker.endDate.format('A')
			}
		}
	};
	
	_.each(notifyBeforeData, function (v, k) {
		payload[k] = v;
	});
	
	payload = jQuery.extend({}, payload, timepayload);
	jQuery(".applyBtn").removeClass('disabled').text(I18n.t('js_translations.datetimepicker.add'));
	jQuery(".cancelBtn").removeClass('disabled').text(I18n.t('js_translations.datetimepicker.cancel'));
	history.pushState(null, "", location.href.split("?")[0]);
	
	return payload;
}

function get_itil_calendar_data(picker) {
	history.pushState(null, "", location.href.split("?")[0]);
	
	return {
		due_by_date: picker.startDate.format(getDateFormat('datetime_placeholder')),
		due_by_time: picker.startDate.format(current_user_time_format['moment']),
		notify_before: jQuery('.task_itil_calendar').find('.itil_timer_type').val()
	}
}

function resetSubTaskForm() {
	var defaultAvatarLink = jQuery('.default_user_img img').attr('src');

	var $previewPic = jQuery('#add_new_subtask .subtask_member_img > .preview_pic');

	$previewPic.removeClass(function(index, className){
		return (className.match(/(^|\s)profile-bg-\S+/g) || []).join(' ');
	});
	$previewPic.removeClass('thumb avatar-text text-center').text('');

	var $previewImage = $previewPic.find('>img').length > 0 ? $previewPic.find('>img') : ($previewPic.append(jQuery('<img/>').addClass('thumb'))).find('img')
	$previewImage.attr({'src': defaultAvatarLink, 'alt': ''});

	jQuery('.add_new_subtask_calender').find('.ficon-calendar').css('color', '#222');
	jQuery('#add_new_subtask_input').val('');
	jQuery('.add_subtask_wrapper').addClass('hide');
}

function initCalender(el, itil, options) {
	var singleDatePicker = !!itil;
	var root = el.split(' ')[0];
	var fsTimePicker12Hour = current_user_time_format['default'];
	options = options || {};
	var string_options = options['strings'] || {};
	
	var _options = {
		timePicker: true,
		parentEl: root,
		notify: true,
		itil: itil,
		singleDatePicker: singleDatePicker,
		timePickerIncrement: 15,
		showDropdowns: true,
		minDate: new Date('1/1/1900'),
		format: options['format'] || window.getDateFormat('datetime_placeholder'), // DD-MM-YYYY | MM-DD-YYYY
		autoApply: false,
		buttonClasses: ['btn'],
		applyClass: '',
		cancelClass: '',
		timePicker12Hour: fsTimePicker12Hour,
		locale: {
			applyLabel:   string_options['applyLabel']   || I18n.t('js_translations.datetimepicker.add'),
			cancelLabel:  string_options['cancelLabel']  || I18n.t('js_translations.datetimepicker.cancel'),
			notifyBefore: string_options['notifyBefore'] || I18n.t('js_translations.datetimepicker.notifyBefore'),
			never:        string_options['never']   	 || I18n.t('js_translations.datetimepicker.never'),
			startDate:    string_options['startDate'] 	 || I18n.t('js_translations.datetimepicker.start_date'),
			endDate:      string_options['endDate'] 	 || I18n.t('js_translations.datetimepicker.end_date'),
			minutes:      string_options['minutes'] 	 || I18n.t('js_translations.datetimepicker.minute_s'),
			hours:        string_options['hours'] 		 || I18n.t('js_translations.datetimepicker.hour_s'),
			days:         string_options['days'] 		 || I18n.t('js_translations.datetimepicker.day_s'),
			weeks:        string_options['weeks'] 		 || I18n.t('js_translations.datetimepicker.week_s')
		}
	};
	
	if(!itil) { // project task
		
		var start = options['startDate'];
		var due = options['endDate'];
		var min = options['minDate'];
		var max = options['maxDate'];
		
		_options = _.extend(_options, {
			startDate: start,
			endDate: due,
			minDate: min
		});
		if(options['maxDate']) {
			_.extend(_options, {maxDate: max});
		}
	}
	
	jQuery(el).bootstrapDaterangepicker(_options);
	
	jQuery(root + ' .daterangepicker_start_input').hide();
	jQuery(root + ' .daterangepicker_end_input').hide();
}

function resetSubTaskCalendar() {
	var time_val = current_user_time_format['set_midnight'].split(':')[0];
	setTime('.add_new_subtask_calender', '.calendar.left', time_val, '00', 'AM');
	setTime('.add_new_subtask_calender', '.calendar.right', time_val, '00', 'AM');
	setNotify('.add_new_subtask_calender', 0, '', '');

	// Date part alone rests automatically. So no need explicitly.
	// setDate('.add_new_subtask_calender .ficon-calendar', moment.utc().format('DD MM YYYY'), moment.utc().format('DD MM YYYY'), true);
}

function setDate(el, start, end, project) {
	var picker = jQuery(el).data('bootstrapdaterangepicker');
	picker.setStartDate(start);
	picker.setEndDate(start); // Hack !! Single
	project && picker.setEndDate(end);
}

function setTime(el, calendar_pos, hour, min, clock) {
	var hour = parseInt(hour);
	var twelve_hr_format = current_user_time_format['default'];
	if(twelve_hr_format){
		hour = hour === 0 ? 12 : hour;
		if(hour > 12) {
			hour = hour - 12;
		}
	}
	var min = parseInt(min);
	var clock = clock.toUpperCase();

	var $calTime = jQuery(el).find(calendar_pos).find('.calendar-time');
	
	/* Single trigger event sets values in all three selects. So only one trigger is needed. */
	var hr_element = $calTime.find('select.hourselect');
	var min_element = $calTime.find('select.minuteselect');
	var ampm_element = $calTime.find('select.ampmselect');
	var trigger_element = twelve_hr_format ? ampm_element: min_element;
	hr_element.val(hour);
	min_element.val(min);
	ampm_element.val(clock);
	trigger_element.trigger('change');
}

function setItilNotify(val) {
	if(val === "Never") {
		jQuery('.itil_timer_type').val(0).trigger('change');
	} else {
		var min;
		var num = val.split(' ');
		if(num[1] && (num[1].toLowerCase() === "hours" || num[1].toLowerCase() === 'hour')) {
			min = num[0] * 60 * 60
		} else {
			min = num[0] * 60;
		}
		jQuery('.itil_timer_type').val(min).trigger('change');
	}
}

/**
 * Updates the notify time section of the task duration
 *
 * @param el: String 			[Duration element]
 * @param notify_type  			[0(never) | true(before start date) | false(before end date)]
 * @param time_unit: String 	['minutes' | 'hours' | 'days' | 'weeks']
 * @param notify_value:String	[Time value]
 */
function setNotify(el, notify_type, time_unit, notify_value) {
	var $el = jQuery(el);
	notify_type = notify_type + '';
	var notifyTypeVal = (notify_type === 'true') ? 1 : (notify_type === 'false' ? 2 : 0);
	$el.find('.date_type').val(notifyTypeVal).trigger('change');
	
	if(notifyTypeVal > 0) {
		time_unit = (time_unit.slice(-1) === "s") ? time_unit : (time_unit + 's');
		$el.find('.units_list').val(time_unit.toLowerCase()).trigger('change');
		$el.find('.value_list').val(parseInt(notify_value));
	}
}

/**
 * Update task property changes in tasks dashboard
 *
 * @param res: Object		[Task update response]
 * @param element: String	[Updating element]
 * @param _id: String		[Taskable display id | Itil id]
 * @param extras: Object	[Extra params]
 */
function real_time_dashboard(res, element, _id, extras) {

	if(!isTasksDashboard())
		return;

	var id, el = null;
	if(res['taskable_display_id'] || parseInt(_id)) {
		id = res['taskable_display_id'] ? res['taskable_display_id'] : parseInt(_id);
		el = jQuery('#task_dashboard').find('.task-holder[data-prj-id="' + id + '"][data-task-id="' + res.id + '"]');
	} else {
		['ticket_id', 'release_id', 'change_id', 'problem_id'].every(function (key) {
			if(key in res) {
				id = res[key];
				return false;
			}
			return true;
		});
		el = jQuery('#task_dashboard').find('.task-holder[data-itilid="' + id + '"][data-task-id="' + res.id + '"]');
	}
	
	var getCurrentFilter = function(){
		var $activeTab = jQuery('#task_dashboard ul#task_dashboard_tabs li.active > a');
		return $activeTab.attr('id').split('_')[0];
	};

	var updateStatus = function (res, statusTexts, rootEl) {
		var statusText = "";
		if(res.status)
			statusText = (statusTexts && statusTexts[res.status]) || '';
		// el.find('.task_details').children().next().text(statusText);
		
		function showDefaultImageOnEmpty() {
			var $currentTab = rootEl.parent();
			var tabContent = $currentTab.find('.task-holder').filter(function(){return jQuery(this).css('display') != 'none'}).length;
			if(tabContent){
				$currentTab.find('.info_message_v2.mt20').addClass('hide');
			}else{
				$currentTab.find('.info_message_v2.mt20').removeClass('hide');
			}
		}

		function fade(direction, delayInSecs){
			rootEl['fade' + direction].call(rootEl, delayInSecs * 1000, function() {
				showDefaultImageOnEmpty();
			});
		}

		if(rootEl) { // mark as complete case
			var completedFilter = (getCurrentFilter() === 'completed');
			if(completedFilter) { // hide open tasks
				(res.status !== 3 ) ? fade('Out', 1) : fade('In', 0.5);
			} else { // hide completed tasks
				(res.status === 3 ) ? fade('Out', 1) : fade('In', 0.5);
			}
		}
	};
	
	switch (element) {
		case 'status':
			updateStatus(res, extras && extras['statusTexts']);
			real_time_dashboard(res, 'mark_as_completed', _id, extras);
			break;
		case 'mark_as_completed':
			var status_flag = el.find('.task-check');
			var root_el = status_flag.parent();
			if(root_el.hasClass('completed_task') && res.status !== 3) {
				root_el.removeClass('completed_task');
				status_flag.children().removeClass('ficon-refresh');
				status_flag.children().addClass('ficon-checkmark-round');
			} else if(res.status === 3) {
				root_el.addClass('completed_task');
				status_flag.children().addClass('ficon-checkmark-round');
			}
			updateStatus(res, extras && extras['statusTexts'], root_el);
			break;
		case 'title':
			var wsLogo = extras && extras.wsData
				? HBSUtils.getPartials("workspace")["_logo"]({
					workspace_logo: extras.wsData.logoPresent ? extras.wsData.logoUrl : null,
					name: extras.wsData.text,
					preferences: { logo_id: extras.wsData.logoId },
					wrapper_class: 'logo-inline',
					hideWsName: true,
					logo_cls: 'mini-drop'
				}) // update new logo
				: el.find('.ws-logo-name-wrapper').prop('outerHTML'); // use existing logo
			
			wsLogo = wsLogo ? wsLogo + '&nbsp;&nbsp;' : ''; // add spacing as existing in erb;

			el.find('.task-description').html(wsLogo + '#TSK-' + res.display_id + ' ' + '<span>' + res.title + '</span>');

			break;
		case 'date':
			var update_date = el.find('.task-status').children().next();
			update_date.find('.task-status-text').text(moment(res.due_date).format('DD MMM'));
			var isDuePast = moment(res.due_date).diff(moment(new Date())) < 0;
			if(isDuePast)
				update_date.find('.task-status-text').addClass('due');
			else
				update_date.find('.task-status-text').removeClass('due');
			break;
	}
}

/**
 * Fetches content for task detail slide pane and opens it
 *
 * @param containerId:String  [Target container id]
 * @param url:String  		  [URL to fetch pane content]
 * @param successCb:Function  [Callback on success]
 * @param failureCb:Function  [Callback on error]
 */
function fetchSidePaneDataWithUrl(containerId, url, successCb, failureCb){
	var slide_obj = (getHtmlDirection() === "rtl") ? {"left": "0"} : {"right": "0"};
    jQuery.ajax({
        url: url,
        type: 'GET',
        dataType: 'script',
        beforeSend: function () {
            jQuery(".modal_task_container").html("<div class='sloading loading-small loading-block'></div>");
            jQuery("#body-container").find("#"+containerId).animate(slide_obj, 500);
            jQuery("#SearchBar .ficon-close").click();
        },
        success: function () {
            jQuery(".modal_task_container").find('.loading-small').remove();
            var $closeBtn = jQuery('a#task_modal_close');
            // hack for safari - side pane close button pushed inside
            if(!jQuery.browser.chrome && jQuery.browser.webkit) {
                $closeBtn.length && $closeBtn.addClass('safari');
                $closeBtn.hide();
            }
            setTimeout(function (){$closeBtn.fadeIn("fast");}, 250);
            jQuery("#"+containerId).animate(slide_obj, 500, function () {
                jQuery("#"+containerId).trigger('slideopen');
            });
            jQuery('.nav_right').css('z-index', 0);
            jQuery('.header-tabs li a').css('z-index', 1);
            successCb && successCb(true);
        },
        error: function () {
			failureCb && failureCb(false);
		}
    });
}

/**
 * Fetches time entry content for task detail slide pane and opens it
 * @param containerId:String  [Target container id]
 * @param url:String  		  [URL to fetch pane content] 
 * @param successCb:Function  [Callback on success]
 * @param failureCb:Function  [Callback on error]
 **/

function fetchSidePaneTimeEntryDataWithUrl(containerId, url, successCb, failureCb, element_id){
	var slide_obj = (getHtmlDirection() === "rtl") ? {"left": "0"} : {"right": "0"};
    jQuery.ajax({
        url: url,
        type: 'GET',
        dataType: 'script',
        beforeSend: function () {
            jQuery("#body-container").find("#"+containerId).animate(slide_obj, 500);
            jQuery("#SearchBar .ficon-close").click();
        },
        success: function (data) {

            jQuery(".task_modal_header").hide();
			jQuery(".total_modal_container").hide();
			jQuery("#task_time_entry_container").show();

            var $closeBtn = jQuery('a#task_modal_close');
            $closeBtn.show();

            // hack for safari - side pane close button pushed inside
            if(!jQuery.browser.chrome && jQuery.browser.webkit) {
                $closeBtn.length && $closeBtn.addClass('safari');
                $closeBtn.hide();
            }
            setTimeout(function (){$closeBtn.fadeIn("fast");}, 250);
            jQuery("#"+containerId).animate(slide_obj, 500, function () {
                jQuery("#"+containerId).trigger('slideopen');
            });
            jQuery('.nav_right').css('z-index', 0);
            jQuery('.header-tabs li a').css('z-index', 1);

            successCb && successCb(true, element_id);

        },
        error: function (e) {
        	failureCb && failureCb(false, element_id);
		}
    });
}

/**
 * Closes task modal - in Project Time enteries
 */
jQuery(document).off("click", ".task_modal_close_btn").on("click", ".task_modal_close_btn", function (e) {
	e.preventDefault();
	closeModal(function(){
		jQuery("#modal_task_container").removeClass('active').trigger('slideclose');
	});
});

/**
 * Opens New Time Entry form
 */
jQuery(document).off("click", ".add-new-time-entry-btn").on("click", ".add-new-time-entry-btn", function(ev) {
	jQuery(".new-time-entry").hide();
	jQuery(".add-time-entry-form-container").slideDown();
});

/**
 * Opens Edit Time Entry form
 */
jQuery(document).off("click", ".edit_time_entry").on("click", ".edit_time_entry", function(e){
    var form_id = jQuery(this).data("edit-time-entry-container");
    e.preventDefault();
    jQuery(form_id).slideDown()
    jQuery(this).parents('.time_entry_details').hide();
});


/**
 * Task details slide close chores
 */
jQuery(document).off('slideclose').on('slideclose', "#modal_task_container", function(){

	// Reset z-index for the nav-right components in the main nav bar(calendar, new, search) on every panel close event
	jQuery('.nav_right').css('z-index', 10);
	jQuery('.header-tabs li a').css('z-index', 5);
	jQuery('.top_nav').css('pointer-events','initial');

	// show scrollToTop floating button on slide close
	var $scrollToTop = jQuery('body i#scroll-to-top');
	$scrollToTop.hasClass('visible') && $scrollToTop.css('display', 'block');
});

/**
 * Fetch HTML content for task detail side pane with given project id & task id
 *
 * @param projectId: String
 * @param taskId: String
 * @param fromDashboard: Boolean  [Is launched from task dashboard?]
 */
function openTaskDetailSidePanel(projectId, taskId, fromDashboard) {
	var url = ItilUtil.createUrl('projects', projectId, 'tasks', taskId);
	var slide_obj = (getHtmlDirection() === "rtl") ? {"left": "0"} : {"right": "0"};
	if(fromDashboard) {
		url = url + '?my_task=true'
	}

	jQuery("#modal_task_container").addClass('active');

	fetchSidePaneDataWithUrl('modal_task_container', url);
}

/**
 * Closes the task slide panel and triggers 'slideclose' event on animation complete
 */
function closeTaskDetailSidePanel() {
	jQuery("#modal_task_container #taskFlash").hide();
	var slide_obj = (getHtmlDirection() === "rtl") ? {"left": "-600px"} : {"right": "-600px"};
	jQuery("#modal_task_container").animate(slide_obj, 500, function () {
		jQuery("#modal_task_container").removeClass('active').trigger('slideclose');
	});
}

/**
 * Parse 'notify before' value from the task duration into subcomponents
 *
 * @param notifyBefore:String
 * @returns Object {{beforeStart: boolean, notifyBefore: number, timeUnit: am/pm }}
 */
function parseNotifyBefore(notifyBefore){
	var timeFactors = { weeks: 7*24*60*60, days: 24*60*60, hours: 60*60, minutes: 60 };
	var result = { beforeStart: notifyBefore < 0 };
	_.each(timeFactors, function(v,k){
		if(notifyBefore % v !== 0 ) return;
		result['notifyBefore'] = (Math.abs(notifyBefore)/v);
		result['timeUnit'] = k;
	});
	return result;
}
