window.App = window.App || {};
window.App.Tickets = window.App.Tickets || {};
window.App.Tickets.TicketDetail = window.App.Tickets.TicketDetail || {};
(function($) {

var activeForm, savingDraft, draftClearedFlag, draftSavedTime,dontSaveDraft, replyEditor, draftInterval, htmlOnLoad;
// ----- SAVING REPLIES AS DRAFTS -------- //
save_draft = function(content) {
	if ($.trim(content) != '') {
		$(".ticket_show #reply-draft").show().addClass('saving');
		$(".ticket_show #reply-draft").parent().addClass('draft_saved');

		$(".ticket_show #draft-save").text(TICKET_DETAILS_DATA['draft']['saving_text']);
		savingDraft = true;
		$.ajax({
			url: TICKET_DETAILS_DATA['draft']['save_path'],
			type: 'POST',
			data: {draft_data: content},
			success: function(response) {
				$(".ticket_show #draft-save")
					.text(TICKET_DETAILS_DATA['draft']['saved_text'])
					.attr('data-moment', new Date());
				$(".ticket_show #reply-draft").removeClass('saving');				
				savingDraft = false;
				TICKET_DETAILS_DATA['draft']['saved'] = true;
			}
		})
	}
}

autosaveDraft = function() {
	if(dontSaveDraft == 0 && TICKET_DETAILS_DATA['draft']['hasChanged']) {
		var content = $('#cnt-reply-body').getCode();

		if ($.trim(content) != '') 
			save_draft(content);
	}

	TICKET_DETAILS_DATA['draft']['hasChanged'] = false;
}

triggerDraftSaving = function() {
	dontSaveDraft = 0;
	draftInterval = setInterval(autosaveDraft, 30000);
}

stopDraftSaving = function() {
	dontSaveDraft = 1;
	clearInterval(draftInterval);
}

var sanitizeConversationForm = function(form){
	var sanitizable_content = ["cnt-note", "cnt-fwd", "cnt-reply","cnt-note-body", "cnt-fwd-body", "cnt-reply-body"];
	for(var i=0; i<sanitizable_content.length; i++){
		form.find("div.redactor_editor #"+sanitizable_content[i]).removeAttr("id");
	}
	form.find("div.redactor_editor").trigger("input");
}
var _clearDraftDom = function() {
	$(".ticket_show #reply-draft").hide();
	$(".ticket_show #reply-draft").parent().removeClass('draft_saved');
	draftClearedFlag = true;
}
clearSavedDraft = function(editorId){
	$.ajax({
		url: TICKET_DETAILS_DATA['draft']['clear_path'],
		type: 'delete'
	});
	TICKET_DETAILS_DATA['draft']['clearingDraft'] = true;
	if(editorId != "cnt-reply-body"){
		$("#"+editorId).val("");
	}
	else{
		$("#"+editorId).setCode(TICKET_DETAILS_DATA['draft']['default_reply']);
	}
	TICKET_DETAILS_DATA['draft']['hasChanged'] = false;
	TICKET_DETAILS_DATA['draft']['saved'] = false;
	_clearDraftDom();
}

remove_file_size_alert = function(element){
	var _form = $(element).parents('form');
	$('#file_size_alert_' + _form.data('cntId')).hide();
}

// ----- END OF DRAFT JS ---- //


var dontAjaxUpdate = false;

silenceTktFieldsUpdate = function() {
	dontAjaxUpdate = false;
}

unsilenceTktFieldsUpdate = function() {
	dontAjaxUpdate = true;
}

showHideDueByDialog = function(showHide){
	if(showHide){
		var duedate_container = $("#duedate-dialog-container").detach();
		$('#due-by-element-parent').append(duedate_container);
	   
		$("#duedate-dialog-container").show();
		$("#due-date-dialog").fadeIn();
		$("#due-date-dialog").position({
			of: $( "#due-by-element-parent" ),
			my: "right top",
			at: "left top"
		});
		
		$("#due-date-dialog").css({top: $("#due-date-dialog").position().top + 175 });
		$("#due-date-dialog").css({left: $("#due-date-dialog").position().left + 295 });
	}else{
		$("#due-date-dialog")
			.fadeOut(300, function(){
				$("#duedate-dialog-container").hide();
				var duedate_container = $("#duedate-dialog-container").detach();
				$('#Pagearea').append(duedate_container);
			});
	}
	$( "#edit-due-by-time" ).removeClass("highlight-text");
}




function dueDateSelected(date){
	new Date(date);
}

swapEmailNote = function(formid, link){
	$('#TicketPseudoReply').hide();
	

	if((activeForm != null) && ($(activeForm).get(0).id != formid))
		$("#"+activeForm.get(0).id).hide();


	activeForm = $('#'+formid).removeClass('hide').show();
	$.scrollTo('#'+formid, {offset: 100});
	if (activeForm.data('type') == 'textarea') {
		//For Facebook and Twitter Reply forms.
		$element = $('#' + formid + ' textarea').get(0);
		$element.value = $(link).data('replytoHandle');
		$element.value += $element.value.length ? " " : "";
		setCaretToPos($element, $element.value.length);
	} else {
		//For all other reply forms using redactor.
		invokeRedactor(formid+"-body",formid);
		
		if (link && $(link).data('noteType') === 'fwd') {
			$('.forward_email input').trigger('focus');
		} 
		
		if($.browser.mozilla){
			$('#'+formid+"-body").insertHtml("<div/>");//to avoid the jumping line on start typing 
		}
		$('#'+formid+"-body").getEditor().on('blur',function(){
			try{
				$('#'+formid+"-body").data('focus_node',document.getSelection().getRangeAt(0).endContainer);
				$('#'+formid+"-body").data('focus_node_offSet',document.getSelection().getRangeAt(0).endOffset);
			} catch (e) {}
		});

		//Global variable to check innerhtmls being equal during load and during submit for solving reply inline issue.
		if(formid == "cnt-reply" && document.querySelector('#HelpdeskReply .redactor_box div.freshdesk_quote')){
			htmlOnLoad = document.querySelector('#HelpdeskReply .redactor_box div.freshdesk_quote').innerHTML;
		}
	}
	window.AgentCollisionShow.reply_event();
	activeForm.trigger("visibility")

	//Draft Saving for Reply form
	if (formid == 'cnt-reply') {
		dontSaveDraft = false;
		if (!savingDraft){
			TICKET_DETAILS_DATA['draft']['hasChanged'] = false;
			triggerDraftSaving();
			if (!draftClearedFlag) {
				$("#draft-save").text(TICKET_DETAILS_DATA['draft']['saved_text']);
				$("#reply-draft").show();
				$(".ticket_show #reply-draft").parent().addClass('draft_saved');
			}else{
				$("#reply-draft").hide();
				$(".ticket_show #reply-draft").parent().removeClass('draft_saved');
			}
		}
	} else {
		stopDraftSaving();
	}
}

insertIntoConversation = function(value, element_id, cannedRespId, isMlSuggestedItem){
	var tweet_area = $('#cnt-tweet');
	element_id = element_id || $('#canned_response_show').data('editorId');
	$element = $("#" + element_id);
	value = DOMPurify.sanitize(value);
	if(tweet_area.css("display") == 'block'){
		get_short_url(value, function(bitly){
				insertTextAtCursor( $('#send-tweet-cnt-tweet-body'), bitly || value );
				$('#send-tweet-cnt-tweet-body')
						.trigger("focus")
						.trigger("keydown");
		});         
	}

	$('#canned_responses').modal('hide');

	if($element){
		if(element_id == "send-tweet-cnt-reply-body" || element_id == "send-fb-post-cnt-reply-body" || element_id == "send-mobihelp-chat-cnt-reply-body"){
			var textValue = jQuery("<div />").html(value).text();
			$element.focus();
			insertTextAtCursor($element.get(0), textValue);
			$element.keyup(); // to update the SendTweetCounter value
		}
		else{
			insertOnCursorPositionAndScroll($element, value);
		}
	}

	var feedbackType;
	if (isMlSuggestedItem != null) {
		if (isMlSuggestedItem) {
			feedbackType = 'INDIVIDUAL_POSITIVE'
		} else {
			feedbackType = 'NON_SUGGESTED_INDIVIDUAL_POSITIVE'
		}

		callApiWhenIdle(function() {
			privateApiAjax({
				url: API_V2_PATH + '/tickets/' + TICKET_DETAILS_DATA.displayId + '/suggestion_feedback',
				type: 'PUT',
				data: ItilUtil.jsonStringifyWrapper({
					"feedbacks": {
						"CR": {
							"feedback_type": feedbackType,
							"suggestion_ids" : [parseInt(cannedRespId)]
						}
					}
				}),
				contentType: "application/json"
			});
		});
	}
	
	return;
}

getCannedResponse = function(ticketId, cannedRespId, options) {
	if(jQuery("#show_more").hasClass("hide"))
		notePosition = jQuery("#all_notes .conversation").length;
	else
		notePosition = jQuery("#all_notes .conversation").length + parseInt(jQuery("#show_more .count_number.not_on_loading").text());

	var feedbackQueryParam = '';
	if (options.hasPredictiveIntelOn) {
		feedbackQueryParam = '&is_ml_suggested_item=' + options.isMlSuggestedItem;
	}
	$.ajax({
		type: 'GET',
		url: '/helpdesk/canned_responses/show/'+ticketId+'?ca_resp_id='+cannedRespId+'&position='+notePosition+'&editor_id='+ (options.editorId || '') + feedbackQueryParam,
		contentType: 'application/text',
		dataType: "script",
		async: true
	});
	return true;
}


showHideToEmailContainer = function(){
	$(".toEmailMoreContainer").toggle();
	if($(".toEmailMoreContainer").css("display") == "inline"){
		$(".toEmailMoreLink").text('');
	}
}

TICKET_DETAILS_DOMREADY = function(options) {

var defaultTicketSources = options.defaultTicketSources;

activeForm = null, savingDraft = false, draftClearedFlag = TICKET_DETAILS_DATA['draft']['cleared_flag'];
$('#ticket_original_request *').css({position: ''}); //Resetting the Position
$('body').on("change.ticket_details", '#helpdesk_ticket_group_id' , function(e){
	$('#TicketProperties .default_agent')
		.addClass('loading-right');

	var group_id = $('#helpdesk_ticket_group_id').val();
	$.ajax({type: 'GET',
		url: '/helpdesk/commons/group_agents/' + group_id,
		contentType: 'application/text',
		success: function(data){
			$('#TicketProperties .default_agent select')
				.html(data)
				.trigger('change');

			$('#TicketProperties .default_agent').removeClass('loading-right');
  }
	});
});

$('body').on('mouseover.ticket_details', ".ticket_show #draft-save", function() {
	var hasMoment = $(this).attr('data-moment');
	// Checking if moment exists and if the draft has been saved for the current view.
	if(hasMoment && moment){
	  $(this).attr('title', moment(hasMoment).fromNow());
	}
});

// Attach file button click action
$('body').on('click.ticket_details', '.add_attachment', function() {
	$(this).siblings('.original_input').trigger('click');
});

// This has been moved as a on click event directly to the cancel button 
// jQuery('input[type="button"][value="Cancel"]').bind('click', function(){cleardraft();});

// Functions for Select2
var formatPriority = function(item) {
	return "<i class='priority_block priority_color_" + item.id + "'></i>" + item.text.fs_escapeHTML();
}

var escapePriority = function (markup) {
	if (markup && typeof(markup) === "string") {
		return markup.replace(/&/g, "&amp;");
	}
	return markup;
}
var defaultSelect2Format = function(item) {
	return item.text.fs_escapeHTML();
}

var formatTag = function(item) {
	return item.value;
}


// ----- CODE FOR REVERSE PAGINATION ------ //

var updateShowMore = function() {

	var total_count, loaded_items;
	loaded_items = $('[rel=activity_container] .conversation').length;
	total_count = TICKET_DETAILS_DATA['total_notes'];
	
	if (loaded_items < total_count) {
		var remaining_notes = total_count - loaded_items;
		$('#show_more [rel=count-total-remaining]').text(total_count - loaded_items);
		
		$('#show_more').removeClass('hide');
		return true;
	} else {
		$('#show_more').addClass('hide');
		return false;
	}
}

var fetchMoreAndRender = function(ev, cb) {
	ev.preventDefault();

	$('#show_more').addClass('loading');
	
	var href = TICKET_DETAILS_DATA['notes_pagination_url'] + "&offset=" + $('[rel=activity_container] .conversation:visible').length;

	$.get(href, function(response) {

		$('#show_more').removeClass('loading').addClass('hide');
		$('[rel=activity_container]').prepend(response);
		trigger_event("ticket_show_more",{})
		if (updateShowMore()) updatePagination();
		try {
			freshfonePlayerSettings();
		} catch (e) { 
			console.log("freshfonePlayerSettings not loaded");
		}

		try {
			// retries remaining annotations after more notes are loaded
			if(!!App && !!App.CollaborationModel && !!App.CollaborationModel.restoreAnnotations) {
				App.CollaborationModel.restoreAnnotations();
			}
		}
		catch(e) {
			console.log("No way to restore Collaboration's annotations.");
		}

		if(typeof cb === "function") {cb(response);}
	});
}

window.App.fetchMoreAndRender = fetchMoreAndRender;

var updatePagination = function() {
	//Unbinding the previous handler:
	$('#show_more').off('click.ticket_details');
	$('#show_more').on('click.ticket_details', fetchMoreAndRender);
}

$('body').on('click.ticket_details','#checkfreshfoneaudio',function(ev){
		ev.preventDefault();
		window.location.reload(true);
});
// ----- END FOR REVERSE PAGINATION ------ //

changeStatusTo = function(status) {
	isStatusOptionRemovedByBusinessRules = ($('#helpdesk_ticket_status').find('option[value="' + status + '"]').length == 0)

	// when the status <option> is removed by business rules set options/remove options, we need a special handling.
	if(isStatusOptionRemovedByBusinessRules){
		return;
	}

	$('#helpdesk_ticket_status option').prop('selected', false);
	$('#helpdesk_ticket_status option[value=' + status + ']').prop('selected', true);
	$('#helpdesk_ticket_status').trigger('change');
}

refreshStatusBox = function() {
	$.ajax({
		url: TICKET_DETAILS_DATA['status_refresh_url'],
		success: function(response) {
			$('#due-by-element-parent').replaceWith(response)
			$('#due-by-element-parent').show('highlight',3000);
		}
	});
}

var scrollToError = function(){
	var errorLabel = $("label[class='error'][style!='display: none;']");
	var elem = errorLabel.parent().children().first();
	setTimeout(function() { $.scrollTo(elem); }, 100 );
}

// For Setting Due-by Time


	
		
	$("#due-date-options").change(function(){
		if(this.value == 'specific'){
			if(!$("#due-date-picker").data('datepicker')){
				$( "#due-date-picker" ).datepicker({
					showOtherMonths: true,
					selectOtherMonths: true,
					changeMonth: true,
					changeYear: true,
					onSelect: function(dateText, inst) {
						selectedDate = new Date(inst.selectedYear, inst.selectedMonth, inst.selectedDay);
						$("#due-date-value").html( moment(selectedDate).format(getDateFormat('moment_date_with_week')) );
						CalcSelectedDateTime();
					}
				});
			}
			toggleDateCalender(true);
		}	
		else
			toggleDateCalender(false);
	});
	
	$("#due_by_hour, #due_by_minute, #due_by_am_pm").change(CalcSelectedDateTime);
		
	$("#set-date-time").click(function(){
		if(!$("#due-date-picker").data('datepicker')){
			$( "#due-date-picker" ).datepicker({
				showOtherMonths: true,
				selectOtherMonths: true,
				changeMonth: true,
				changeYear: true,
				onSelect: function(dateText, inst) {
					selectedDate = new Date(inst.selectedYear, inst.selectedMonth, inst.selectedDay);
					$("#due-date-value").html( moment(selectedDate).format(getDateFormat('moment_date_with_week')) );
					CalcSelectedDateTime();
				}
			});
		}
		toggleDateCalender(true);
		$("#due-date-options").val("specific");
		$("#due-date-options").trigger('change');
	});
		
	function toggleDateCalender(showOrHide){
		if(showOrHide){
			$("#due-date-button").hide();
			$("#due-date-calender").slideDown(300);
		}   
		else{
			$("#due-date-button").show();
			$("#due-date-calender").slideUp(300);
		}
	}
	
	$("#Pagearea").on('click', '#edit-dueby-time',function(){
		showHideDueByDialog(true);
	});
	
	$("#due-date-overlay").click(function(){
		showHideDueByDialog(false);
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
		
		if (TICKET_DETAILS_DATA['created_on'] > _date_time){
			$("#calender-buttons").hide();
			$("#calender-info").show();
		}else{
			$("#calender-buttons").show();
			$("#calender-info").hide();
		}  
		var engMoment = moment(_date_time);
		if(window.hasUpdatedPlugins){
			return engMoment.locale("en").format("ddd MMM DD YYYY HH:mm:ss") +" GMT"+engMoment.locale("en").format("Z").replace(":","");
		}
		return engMoment.lang("en").format("ddd MMM DD YYYY HH:mm:ss") +" GMT"+engMoment.lang("en").format("Z").replace(":","");
	}
	
	$("#DueDateForm").submit(function(){  
		$("#calender-buttons").addClass("saving-items");
		_date_time = new Date();
		
		if($( "#due-date-options" ).val() == "specific"){
			_date_time = CalcSelectedDateTime();
		} 
		 
		$("#due_by_date_time").val(_date_time);
							
		$.post(this.action, $(this).serialize(), 
					function(data) {
						$("#edit-dueby-time-parent").html(data);
						showHideDueByDialog(false);
						$("#calender-buttons").removeClass("saving-items");
					});
		return false;
	});

// End of Due-by time JS


//Show alert on sending a reply to DM as a tweet
	$('body').on('click.ticket_details', '#tweet-reply-btn', function(e) {
		tweet_type = $(this).data('tweet-type');
    if(tweet_type == 'dm' && jQuery("#tweet_type_selector").is(':hidden')){
      confirm_message = $(this).data('confirm-message');
      if(!confirm(confirm_message)){
      	e.stopImmediatePropagation();
      }
    }
	});

	if (jQuery('.tkt-tabs ul .requester-info-sprite').length < 2) {
		jQuery('.requester-info-sprite').parents('.tkt-tabs').hide();
	}

	$(document).on("click.ticket_details", '#ticket_original_request a, .details a', function(ev){
		this.target = "_blank";
	})
	
	$('body.ticket_details div.tkt-tabs ul.dropdown-menu').each(function(){
		// For each set of tabs, we want to keep track of
		// which tab is active and it's associated content
		var $active, $content, $links = $(this).find('a');

		$active = $($links.filter('[href="'+location.hash+'"]')[0] || $links[0]);
		$active.parent().addClass('active');
		$content = $($active.attr('href'));

		// Hide the remaining content
		$links.not($active).each(function () {
			$($(this).attr('href')).hide();
		});

		// Bind the click event handler
		$(this).on('click.ticket_details', 'a', function(e){

			// Prevent the anchor's default click action
			e.preventDefault();

			// Make the old tab inactive.
			$active.parent().removeClass('active');
			$content.hide();

			// Update the variables with the new link and content
			$active = $(this);
			$content = $($(this).attr('href'));
			$active.parents("ul.dropdown-menu").siblings("a.dropdown-toggle").find("span.requester-info-sprite").removeClass().addClass($active.attr("class"));
			// Make the tab active.
			$active.parent().addClass('active');
			var widget_code = $content.find('textarea');
			$content.append(widget_code.val());
			widget_code.remove();
			$content.show();

		});

		$active.click();
	});


	$("body").on('change.ticket_details', '#helpdesk_ticket_group_id', function(e){
		$('#TicketProperties .default_agent')
			.addClass('sloading loading-small loading-right');	
		$.ajax({type: 'GET',
			url: '/helpdesk/commons/group_agents/'+this.value,
			contentType: 'application/text',
			success: function(data){
				var responder_id = $('#TicketProperties .default_agent').attr("data-original-value");
				$('#TicketProperties .default_agent select')
					.html(data).val(responder_id).trigger('change');
				$('#TicketProperties .default_agent').removeClass('sloading loading-small loading-right');
			  }
		});
	});

	
	$("body").on('click.ticket_details', '.widget.load_on_click.inactive', function(ev){
		var widget_code = $(this).find('textarea');
		$(this).find('.content').append(widget_code.val());
		widget_code.remove();
		$(this).removeClass('inactive load_on_click');
	});

	$("body").on('click.ticket_details', '.widget.load_remote.inactive', function(ev){
		$(this).children('.content').trigger('afterShow');
		$(this).removeClass('inactive load_remote');
	});
	
	$("body").on('click.ticket_details', '.widget:not(.load_remote, .load_on_click, .dialog-widget) > h3', function(ev){
		$(this).parent().toggleClass('inactive');
	});

	$("body").on('click.ticket_details', '[rel=triggerAddTimer]', function(ev){
		ev.preventDefault();
		var timesheets = $('#timesheetlist');
		if(timesheets.length) {
			$('#triggerAddTime').trigger('click');
		} else {
			var timesheetTab = $('#TimesheetTab');
			if(timesheetTab.hasClass('load_remote'))  {
				timesheetTab.trigger('click.ticket_details');
			}
			$('#timesheets_loading').modal('show');
			var timesheetsLoading = setInterval(function() {
				
				if($('#timesheetlist').length) {
				
					$('#triggerAddTime').trigger('click');
					$('#timesheets_loading').modal('hide');
					clearInterval(timesheetsLoading);
				}
			}, 200);
		}
	});


	$("body.ticket_details .ticket_show select").data('placeholder','');

	$(document).on("sidebar_loaded", function () {
		$("select#helpdesk_ticket_priority").select2({
			formatSelection: formatPriority,
			formatResult: formatPriority,
			escapeMarkup: escapePriority,
			specialFormatting: true,
			minimumResultsForSearch: 10,
			dropdownOffset: true
		});
	});

	// Commented for ITIL

	// $('body.ticket_details [rel=tagger]').livequery(function() {
	// 	var hash_val = []
	// 	TICKET_DETAILS_DATA['tag_list'].each(function(item, i){ hash_val.push({ id: item, text: item }); });

	// 	$(this).select2({
	// 		multiple: true,
	// 		data: hash_val,
	// 		quietMillis: 500,
	// 		ajax: { 
 //        url: '/search/autocomplete/tags',
 //        dataType: 'json',
 //        data: function (term) {
 //            return { q: term };
 //        },
 //        results: function (data) {
 //          var results = [];
 //          jQuery.each(data.results, function(i, item){
 //          	var result = escapeHtml(item.value);
 //            results.push({ id: result, text: result });
 //          });
 //          return { results: results }

 //        }
	//     },
	//     initSelection : function (element, callback) {
	//       callback(hash_val);
	//     },
	// 	  createSearchChoice:function(term, data) { 
	// 	  	//Check if not already existing & then return
 //        if ($(data).filter(function() { return this.text.localeCompare(term)===0; }).length===0)
	//         return { id: term, text: term };
	//     }
	// 	});
	// })

	// For Twitter Replybox
	$("body").on("change.ticket_details", '#twitter_handle', function (){
		twitter_handle= $('#twitter_handle').val();
		req_twt_id = $('#requester_twitter_handle').val();
		istwitter = $('#cnt-reply').data('isTwitter');
		if (!istwitter || req_twt_id == "" || twitter_handle == "")        
			return ;

		$.ajax({   
			type: 'GET',
			url: '/social/twitter/user_following?twitter_handle='+twitter_handle+'&req_twt_id='+req_twt_id,
			contentType: 'application/text',
			success: function(data){ 
				if (data.user_follows == true)
				{
					$('#tweet_type_selector').show();
					$('#not_following_message').hide();
				}
				else
				{
					$('#tweet_type_selector').hide();
					$('#tweet_type').val(':mention');
					$('#not_following_message').html(data.user_follows)
					$('#not_following_message').show();
				}
			}
		});
	}); 

	//End of Twitter Replybox JS

	//For Clearing Bcc, Cc email list and hiding those containers
	$('body').on('click.ticket_details', '[rel=toggle_email_container]',function(ev) {
		ev.preventDefault();
		var container = $('#' + $(this).data('container'));
		var select = $('#' + $(this).data('container') + ' select');

		container.toggle();
		if (container.is(':visible')) {
			container.find('.search_field_item input').focus();
			$('#' + $(this).data('toggle-button')).hide();
		} else {
			$('#' + $(this).data('toggle-button')).show();
		}

		if (typeof($(this).data('clear')) != 'undefined' && $(this).data('clear') == true) {
			container.find('li.choice').remove();
			$('#' + $(this).data('toggle-checkbox')).prop('checked', false);
			$('#' + $(this).data('toggle-button')).show();
		} else {
			$('#' + $(this).data('toggle-checkbox')).prop('checked', true);
		}
	});

	$('body').on('click.ticket_details', '[rel=activity_container] .minimizable', function(ev){
		if ($(ev.target).is('a')) return;
		if(($(this).find(".edit_helpdesk_note").length == 0) || ($(this).find(".edit_helpdesk_note").is(":hidden"))){
			$(this).toggleClass('minimized');
		}
	});

	$('body').on('click.ticket_details', '#ticket_detail_refresh_alert', function(ev) {
        jQuery('#ticket_detail_refresh_alert').slideUp('fast', function(){
            window.location = TICKET_DETAILS_DATA['ticket_path'];
        });
	});

	$('body').on('click.ticket_details', ".conversation_thread .request_panel form .submit_btn", function(ev) {
		if(jQuery(this).hasClass("has_attachment_form")){
			var form = jQuery(this).closest("form");
			if(form.valid()) {
				 form.find("input[type='file'][id*='_file']").prop("disabled", true);
			}
		}
		ev.preventDefault();
        if(window.replySubscription)
        {
          window.replySubscription.cancel();
        }
        window.FreshdeskNode.getValue('faye_realtime').faye_subscriptions.splice(window.FreshdeskNode.getValue('faye_realtime').faye_subscriptions.indexOf(window.relySubscription), 1);
		$(this).parents('form').trigger('submit');
	});

	$('body').on('click.ticket_details', ".conversation_thread .request_panel form .cancel_btn", function(ev) {
		ev.preventDefault();
		var btn = $(this);
		if(TICKET_DETAILS_DATA['draft']['saved'] && btn.data('cntId') && btn.data('cntId') == "cnt-reply"){
			if(!confirm(TICKET_DETAILS_DATA['draft']['clear_text'])){
				window.AgentCollisionShow.reply_event();
				return false; 
			} 
        }
		remove_file_size_alert(btn)
		$('#' + btn.data('cntId')).hide().trigger('visibility');
		if (btn.data('showPseudoReply')) 
			$('#TicketPseudoReply').show();

		var _form = $('#' + btn.data('cntId') + " form");

		if (btn.data('clearDraft')) {
			clearSavedDraft(btn.data('editorId'));
			stopDraftSaving();
		}

		if (_form.data('cntId') && _form.data('destroyEditor')){
			$('#' + _form.data('cntId') + '-body').destroyEditor(); //Redactor
			_form.resetForm();
			_form.trigger('reset');
			_form.find('select.select2').trigger('change'); //Resetting select2

			//Removing the Dropbox attachments
			_form.find('.dropbox_div input[filelist]:not(.original_input)').remove();
		}

		if (btn.data('cntId') == "cnt-reply") {
			$('#cnt-reply-body').val(TICKET_DETAILS_DATA['draft']['default_reply']);
		}

		if (_form.attr('rel') == 'forward_form')  {
			//Remove To Address
			_form.find('.forward_email li.choice').remove();
		}

	});

	$('body').on('click.ticket_details', '#time_integration .app-logo input:checkbox', function(ev) {
		$(this).parent().siblings('.integration_container').toggle($(this).prop('checked'));
	});

	function seperateQuoteText(_form){
		//For forward and add note forms
 		var isHTMLUnchanged = true;
		if(_form.data('fulltext')) {
			if((_form.data('cntId') == 'cnt-reply' || _form.data('cntId').match(/cnt-reply-.*/)) && document.querySelector('#HelpdeskReply .redactor_box div.freshdesk_quote')){
				var htmlDuringSubmit = document.querySelector('#HelpdeskReply .redactor_box div.freshdesk_quote').innerHTML;
				isHTMLUnchanged = htmlDuringSubmit == htmlOnLoad;
			}
			var body_text = jQuery('<div class="hide">'+jQuery('#' + _form.data('cntId') + '-body').val()+'</div>'); 
			jQuery("body").append(body_text);
			jQuery('#' + _form.data('cntId') + '-body-fulltext').val(body_text.html());
			//If inner html is changed, then inline reply is made by the user. So, it shouldn't be removed.
			isHTMLUnchanged ? body_text.find('div.freshdesk_quote').remove():"";
			jQuery('#' + _form.data('cntId') + '-body').val(body_text.html());
			body_text.remove();
		}
	}

	$('body').on('submit.ticket_details', ".conversation_thread .request_panel form", function(ev) {

		var _form = $(this);
		if (_form.valid()) {
			_form.find("input[type='file'][id*='_file']").prop("disabled", true);
			if (_form.attr('rel') == 'forward_form' || _form.attr('rel') == 'reply_form')  {
				//Check for To Addresses.              
				if (_form.find('input[name="helpdesk_note[to_emails][]"]').length == 0 )
				{
					alert(I18n.t("js_translations.ticket_details_page.no_email"));
					return false;
				}
			}
			if (_form.find('input[name="helpdesk_note[to_emails][]"]').length > TICKET_DETAILS_DATA['max_email_count']) {
				alert('You can add upto ' + TICKET_DETAILS_DATA['max_email_count'] + ' TO emails');
				return false;
			}

			if (_form.find('input[name="helpdesk_note[cc_emails][]"]').length > TICKET_DETAILS_DATA['max_email_count']) {
				alert('You can add upto ' + TICKET_DETAILS_DATA['max_email_count'] + ' CC emails');
				return false;
			}


			if (_form.find('input[name="helpdesk_note[bcc_emails][]"]').length > TICKET_DETAILS_DATA['max_email_count']) {
				alert('You can add upto ' + TICKET_DETAILS_DATA['max_email_count'] + ' BCC emails');
				return false;
			}

			_form.find('input[type=submit]').prop('disabled', true);

			var statusChangeField = $('#send_and_set');
			if(statusChangeField.data('val') != undefined && statusChangeField.data('val') != "") {

				var propertiesForm = $("#custom_ticket_form");
				if(propertiesForm.valid()) {

					if($.browser.msie || $.browser.msedge) {
						handleIEReply(_form);
						submitTicketProperties();
						return true;
					}
					ev.preventDefault();
					blockConversationForm(_form);
					if(propertiesForm.data('updated')) {
						send_and_set_as(_form, ev, function(){});
		      		}	
				} else {
					ev.preventDefault();
					scrollToError();
				}
			} else {
				if($.browser.msie || $.browser.msedge) {
					handleIEReply(_form);
					return true;
				}
				ev.preventDefault();
				blockConversationForm(_form);
				submitNewConversation(_form, ev, afterTktPropertiesUpdate);
			}
			
		} else {
			_form.find('input[type=submit]').prop('disabled', false);
		}
	});


    $('body').on('submit.ticket_details', '#custom_ticket_form', function(ev) {
		ev.preventDefault(); 
		ev.stopPropagation();
		var tkt_form = $('#custom_ticket_form');
		var child_tickets_count = 0;
		var child_tickets_count_txt = jQuery("#related_ticketsCount").text();
		var minor_ticket_dom = $("#related_tickets #minor_incidents_list");
		var major_ticket_dom = $("#related_tickets").find(".remove_major_incident");
		var ticket_type_dom = $(".ticket_details #helpdesk_ticket_ticket_type");

		if(child_tickets_count_txt) {
			if($('#related_ticketsTab').hasClass('parent-ticket')) {
				child_tickets_count = 0;
			} else {
				child_tickets_count = parseInt(child_tickets_count_txt.replace("(", "").replace(")", ""));
			}
		}

		if (tkt_form.valid()) {

			var relatedTicketsWarning = I18n.t('js_translations.ticket_details_page.esm_related_tickets_warning');
			var requestedItemsWarning = I18n.t('js_translations.ticket_details_page.esm_requested_items_warning');
			var isTypeChangedBetweenRequestTypes = (window.isRequestType(existingTicketType) && window.isRequestType($('.ticket_details #helpdesk_ticket_ticket_type').val()));

			jQuery('#TicketPropertiesFields .number :input').each(function(){
				$(this).val($(this).val().replaceAll(/,/g , ''))
			});

			if($('.ticket_details #helpdesk_ticket_ticket_type').data('updated') && !isTypeChangedBetweenRequestTypes && ($('#related_tickets #minor_incidents_list').is(':visible') ? $('#related_tickets #minor_incidents_list').find(".attach_incident").length > 0 : TICKET_DETAILS_DATA['is_major_ticket']) && ($('#requested_items').find(".info_container").length > 0 || TICKET_DETAILS_DATA['has_requested_items'])) {
				if(confirm(relatedTicketsWarning))
					submitTicketProperties();
	  		}
			else if ($('.ticket_details #helpdesk_ticket_ticket_type').data('updated') && !isTypeChangedBetweenRequestTypes && ($('#requested_items').find(".info_container").length > 0 || TICKET_DETAILS_DATA['has_requested_items'])) {
				if(confirm(requestedItemsWarning))
					submitTicketProperties();
			}
			else if($('.ticket_details #helpdesk_ticket_status').data('updated') && $('#helpdesk_ticket_status').val() == TICKET_CONSTANTS.statuses.closed &&
			 $("#related_ticketsTab").is(":visible") && child_tickets_count > 0 && showAlertFlag ){
				if(confirm('Closing parent will close all associated child tickets. Do you wish to proceed?'))
					submitTicketProperties();
			}
			else if(
				ticket_type_dom.data("updated") &&
				(!isTypeChangedBetweenRequestTypes && window.isRequestType(ticket_type_dom.val())) && // Check if the Ticket is updated from Incident to Service Request
				(
					(minor_ticket_dom.length ? minor_ticket_dom.find(".attach_incident").length : TICKET_DETAILS_DATA.ticket_hierarchy == 2) ||  //Check if there is any child ticket associated to the ticket
					(major_ticket_dom.length ? major_ticket_dom.length : (TICKET_DETAILS_DATA.ticket_hierarchy == 1 && !minor_ticket_dom.length))
				)
			) { //Check if there is any parent ticket associated to the ticket
						if(confirm(I18n.t("js_translations.ticket_details_page.ticket_rel_warning_msg")))
							submitTicketProperties();
			}
			else{
				submitTicketProperties();	
			}
		} else {
			scrollToError();
		}
	});
	var handleIEReply = function(_form) {
		seperateQuoteText(_form);
		if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
			stopDraftSaving();
		}
	}

	var blockConversationForm = function(_form) {
		if (_form.data('panel')) {
			$('#' + _form.data('panel')).block({
				message: " <h1>...</h1> ",
				css: {
					display: 'none',
					backgroundColor: '#e9e9e9',
					border: 'none',
					color: '#FFFFFF',
					opacity:0
				},
				overlayCSS: {
					backgroundColor: '#e9e9e9',
					opacity: 0.6
				}
			});
		}
	}

	var send_and_set_as = function(_form, ev, callback){
		var tkt_form = $('#custom_ticket_form');
		var submit = $('#custom_ticket_form .btn-primary');
		var actual_action = _form.attr('action').split('/').last();
		submit.button('loading');
		submit.attr('disabled','disabled');
		tkt_form.find('input[name=_method]').remove(); //otherwise form submission is considered as PUT
		note_addition_before_submit(_form)
		var form_data = new FormData(jQuery(_form)[0]);
		var tkt_form_serialized = tkt_form.serializeArray();
		for (var i=0; i<tkt_form_serialized.length; i++)
    		form_data.append(tkt_form_serialized[i].name, tkt_form_serialized[i].value.replace(/&#39;/g, "'").replace(/&quot;/g,"\""));
    	if(actual_action == 'reply' || actual_action == 'note'){
    		form_data.append('actual_action', actual_action);
		}
		$.ajax({
			dataType: 'script',
			type: 'POST',
			url: TICKET_DETAILS_DATA["displayId"] + '/conversations/send_and_set_as',
			data: form_data,
			processData: false,
			contentType: false,
			success: function(response, statusCode, xhr) {
				tkt_form.append($('<input type="hidden" name="_method" value="put" />'));	
				if($.trim(response).length){
					if(typeof send_and_set_tkt_obj != "undefined" && send_and_set_tkt_obj != ""){
						if (_form.data('panel')) {
							$('#' + _form.data('panel')).unblock();
							$('#' + _form.data('panel')).hide();
							$('#' + _form.data('panel')).trigger('visibility');
						}

						if (_form.data('cntId') && _form.data('destroyEditor')){
							$('#' + _form.data('cntId') + '-body').destroyEditor(); //Redactor
						}

						_form.resetForm();
						_form.trigger('reset');
						_form.find('select.select2').trigger('change'); //For resetting the values in Select2.

						if (_form.attr('rel') == 'forward_form')  {
							//Remove To Address
							_form.find('.forward_email li.choice').remove();
						}

						if (_form.attr('rel') == 'note_form')  {
							$("#toggle_note_value").val(1).prop("checked",true).trigger("change");
							var submit_btn = _form.find('.submit_btn');
							submit_btn.find('[rel=text]').text(submit_btn.data('defaultText'));
						}

						//Enabling original attachments
						_form.find('.item[rel=original_attachment]').show();
						_form.find('input[rel=original_attachment]').prop('disabled', false);

						try {
							if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
								stopDraftSaving();
								$('#cnt-reply-body').val(TICKET_DETAILS_DATA['draft']['default_reply']);
								_clearDraftDom();
							}	
						} catch(e) {}
						// The above block has been added so that Redactor errors do not restrict further flow.
						

						_form.find('[rel=ajax_params]').remove();
							
						_form.find('input[type=submit]').prop('disabled', false);
						if (_form.data('showPseudoReply')) {
							$('#TicketPseudoReply').show();
						}
						ticket_update_on_success(response, $('#custom_ticket_form'), submit, callback);
					}else{
						_form.find('input[type=submit]').prop('disabled', false);
						Helpdesk.Multifile.resetAll('#'+_form.attr("id"));
						var submit_btn = tkt_form.find('input[type=submit]');
						submit_btn.val(submit_btn.data('defaultText')).toggleClass('disabled').prop('disabled', false);
						if (_form.data('panel')) {
							$('#' + _form.data('panel')).unblock();
						}
						if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
							triggerDraftSaving();
						}
						$("#send_and_set").removeData("val");
					}
				} else {
					_form.find('input[type=submit]').prop('disabled', false);

					if (_form.data('panel')) {
						$('#' + _form.data('panel')).unblock();
					}
					$('#file_size_alert_' + _form.data('cntId')).show();

					if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
						triggerDraftSaving();
					}
					$("#send_and_set").removeData("val");
				}

			},
			error: function(response) {
				
				_form.find('input[type=submit]').prop('disabled', false);

				if (_form.data('panel')) {
					$('#' + _form.data('panel')).unblock();
				}

				if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
					triggerDraftSaving();
				}
				$("#send_and_set").removeData("val");

			}
		})

	}

	var note_addition_before_submit = function(form){

		var format = $('<input type="hidden" rel="ajax_params" name="format" value="js" />');
		form.append(format);
		var input_showing = $('<input type="hidden" rel="ajax_params" name="showing" value="notes" />');
		form.append(input_showing);
		seperateQuoteText(form);
		if (form.data('cntId') && form.data('cntId') == 'cnt-reply') {
			stopDraftSaving();				
		}
	}

	var submitNewConversation = function(_form, ev, callback) {

		callback = callback || function(){};

		_form.ajaxSubmit({
			dataType: 'script',
			iframe: false,
			beforeSubmit: function(values, form){
				note_addition_before_submit(form)
			},
			success: function(response, statusCode, xhr) {
				if($.trim(response).length){
					if(response.indexOf("success")>=0){
						if (_form.data('panel')) {
							$('#' + _form.data('panel')).unblock();
							$('#' + _form.data('panel')).hide();
							$('#' + _form.data('panel')).trigger('visibility');
						}

						if (_form.data('cntId') && _form.data('destroyEditor')){
							$('#' + _form.data('cntId') + '-body').destroyEditor(); //Redactor
						}

						_form.resetForm();
						_form.trigger('reset');
						_form.find('select.select2').trigger('change'); //For resetting the values in Select2.

						if (_form.attr('rel') == 'forward_form')  {
							//Remove To Address
							_form.find('.forward_email li.choice').remove();
						}

						if (_form.attr('rel') == 'note_form')  {
							$("#toggle_note_value").val(1).prop("checked",true).trigger("change");
							var submit_btn = _form.find('.submit_btn');
							submit_btn.find('[rel=text]').text(submit_btn.data('defaultText'));
						}

						//Enabling original attachments
						_form.find('.item[rel=original_attachment]').show();
						_form.find('input[rel=original_attachment]').prop('disabled', false);

						try {
							if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
								stopDraftSaving();
								$('#cnt-reply-body').val(TICKET_DETAILS_DATA['draft']['default_reply']);
								_clearDraftDom();
							}	
						} catch(e) {}
						// The above block has been added so that Redactor errors do not restrict further flow.
						

						_form.find('[rel=ajax_params]').remove();
							
						_form.find('input[type=submit]').prop('disabled', false);
						if (_form.data('showPseudoReply')) {
							$('#TicketPseudoReply').show();
							callback();
						}
					}else{
						_form.find('input[type=submit]').prop('disabled', false);
						Helpdesk.Multifile.resetAll('#'+_form.attr("id"));
						if (_form.data('panel')) {
							$('#' + _form.data('panel')).unblock();
						}
						if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
							triggerDraftSaving();
						}
					}
				} else {
					_form.find('input[type=submit]').prop('disabled', false);

					if (_form.data('panel')) {
						$('#' + _form.data('panel')).unblock();
					}
					$('#file_size_alert_' + _form.data('cntId')).show();

					if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
						triggerDraftSaving();
					}
				}

			},
			error: function(response) {
				
				_form.find('input[type=submit]').prop('disabled', false);

				if (_form.data('panel')) {
					$('#' + _form.data('panel')).unblock();
				}

				if (_form.data('cntId') && _form.data('cntId') == 'cnt-reply') {
					triggerDraftSaving();
				}

			}
		});
	}
	var action_attr = $('#custom_ticket_form').attr("action");
	var submitTicketProperties = function(callback) {
		var tkt_form = $('#custom_ticket_form');
		// preventing the ticket properties from update for setOptions
		if(tkt_form.data('isSetOptionsUsed')) {
			var dropDownSelect = jQuery('#custom_ticket_form ul li select');
			for(var i = 0; i < dropDownSelect.length; i++) {
				if($(dropDownSelect[i]).data('valueCleared')) {
					return false;
				}
			}
			tkt_form.data('isSetOptionsUsed', false);
		}

		var submit = $('#custom_ticket_form .btn-primary');
		submit.button('loading');
		submit.attr('disabled','disabled');
		callback = callback || function(){};

		$.ajax({
			type: 'POST',
			url: tkt_form.attr('action'),
			data: tkt_form.serialize(),
			dataType: 'json',
			success: function(response) {
				if(response.failure && (response.business_rule_errors || response.closure_rules_errors)) {
					error_message = response.business_rule_errors || response.closure_rules_errors;
					toastr.error(error_message, "", {extendedTimeOut : 0, timeOut : 0 });
					setTimeout( function() {
						submit.button('reset');
					}, 1000);
					$('#custom_ticket_form').attr("action", action_attr);
				} else if(response.failure && response.errors.length) {
					var errorContent = '';
					response.errors.forEach((error) => {
						errorContent += '<li>'+ error +'</li>';
					});
					if(errorContent.length !== 0) {
						errorContent = '<div class="errorExplanation change-errors-list"><p>'+I18n.t('js_translations.change_lifecycle.error_fields_list')+'</p><ul>'+errorContent+'</ul></div>';
						toastr.error(errorContent, "", { extendedTimeOut : 0, timeOut : 0 });
					}
					toastr.error(errorContent, "", { extendedTimeOut : 0, timeOut : 0 });
					setTimeout( function() {
						submit.button('reset');
					}, 1000);
					$('#custom_ticket_form').attr("action", action_attr);
				} else {
					ticket_update_on_success(response, tkt_form, submit, callback);
					if(typeof oncallInstance === 'object') {
						oncallInstance && oncallInstance.fetchResponders($('#helpdesk_ticket_group_id').val(), jQuery('#helpdesk_ticket_responder_id').val());
					}
					updateOCSWidget && updateOCSWidget(tkt_form, response);
				}
			},
			error: function(jqXHR, textStatus, errorThrown) {
				submit.text(submit.data('default-text')).prop('disabled',false);
			}
		});
	}

	var ticket_update_on_success = function(response, form, submit, callback){
		ticket_response = response
		if(typeof ticket_response !== "undefined" && ticket_response.planned_effort !== null) {
			form.find("#helpdesk_ticket_planned_effort").val(response.planned_effort).trigger('change');
		}
		if(typeof send_and_set_tkt_obj != "undefined" && send_and_set_tkt_obj != ""){
			ticket_response = send_and_set_tkt_obj
		}
		TICKET_DETAILS_DATA['updating_properties'] = false;
				submit.val(submit.data('saved-text')).addClass('done');
				setTimeout( function() {
					submit.button('reset').removeClass('done');
				}, 2000);

				callback();
				setTicketTags(ticket_response.tags, true, 'body.ticket_details [rel=tagger]', ticket_response.workspace_id);
				form.find("#helpdesk_ticket_priority").val(ticket_response.priority).trigger('change');
				//if ticket is reopened & it assigned to deactivated agent in that case we are nullifying responder id in the backend 
				if(ticket_response.responder_id === null){
					form.find("#helpdesk_ticket_responder_id").val(ticket_response.responder_id).trigger('change');
				}

				if(ticket_response.redirect){
					$('[rel=link_ticket_list]')[0].click();
				}else if(ticket_response.reload){
					window.location.reload();
				} else {
					var statusChangeField = $('#send_and_set');
					if(statusChangeField.length) {
						if(statusChangeField.data('val') != '') {
							refreshStatusBox();
							if(statusChangeField.data('val') == TICKET_CONSTANTS.statuses.resolved || statusChangeField.data('val') == TICKET_CONSTANTS.statuses.closed) {
								$('[rel=link_ticket_list]')[0].click();
							}
							statusChangeField.data('val', '');
						}
					}
					afterTktPropertiesUpdate();
				}
				send_and_set_tkt_obj = "";
				var aws_cloud_flag = $("#custom_ticket_form #helpdesk_ticket_ticket_type").val();
				var aws_cloud_notify = $(".aws_notify_cont"); 
				if(aws_cloud_flag == 'Alert'){
					var aws_nt_btn = $(".clound_nt_icon");
					var status_url="/itil/tickets/"+ form.attr('action').split('/')[3] + "/notifications_status";
					var _sts;
					$.ajax({
						type: 'GET',
						url: status_url,
						dataType: 'json',
						success:function(data){
							aws_cloud_notify.removeClass('hide');
							aws_nt_btn.removeClass('active');
							if(data.notification_status == 1)
								aws_nt_btn.removeClass('active');
							else if(data.notification_status == 0)
								aws_nt_btn.addClass('active');
							else
								aws_cloud_notify.addClass('hide');
							_sts = aws_cloud_notify.hasClass('active')? "enable": "disable" ;
							aws_cloud_notify.attr('title',aws_cloud_notify.attr('data-'+_sts+'-tip'));
						}
					});
				}else
					aws_cloud_notify.addClass('hide');
	}

	var afterTktPropertiesUpdate = function() {
		var postProcess = false,
			tkt_form = $('#custom_ticket_form');
		//Priority, Status, Group, Type, Product
		var fields_to_check = ['priority', 'status', 'group_id', 'ticket_type', 'product', 'source'];
		var is_type_updated = $('.ticket_details #helpdesk_ticket_ticket_type').data('updated') //itil related
		var is_status_updated = $('.ticket_details #helpdesk_ticket_status').data('updated') //itil related
		for(i in fields_to_check) {
			if (typeof(fields_to_check[i]) == 'string' && $('.ticket_details #helpdesk_ticket_' + fields_to_check[i]).data('updated')) {
				postProcess = true;	
				break;
			}
		}
		var ticket_fields = tkt_form.find(':input');
		var data_hash = {};
		var field_name_val = null;
		ticket_fields.each(function() {
			var field_name = $(this).attr('name');
			if($(this).data().updated && field_name)
			{	
				var lbl_val;
				field_name_val = $(this).data('domhelper-name');
				if (field_name_val.indexOf(window.account_attributes.account_id) >-1){
					field_name_val = field_name_val.substring(0, field_name_val.lastIndexOf(window.account_attributes.account_id));
					field_name_val = field_name_val.substring(0, field_name_val.lastIndexOf("_"));
				}
				if($(this).attr("type") == "checkbox"){
				lbl_val = $(this).is(":checked")
				} else {
				lbl_val = $(this).val()
				}

				data_hash[field_name] = {
					value: lbl_val, 
					field_name: field_name_val,
					datatype: $(this).get(0).tagName.toLowerCase(),
					type: field_name.match(/\[.*?\]/)[0] == "[custom_field]" ? "custom_field" : "default" ,
					required: $(this).hasClass('required'),
					name: $(this).find("option:selected").text()
				};
			}
		});
		if (!$.isEmptyObject(data_hash)){
			trigger_event("ticket_fields_updated",data_hash);
		}
		ticket_fields.data('updated', false);

		$("#send_and_set").removeData("val");
		$("#send_and_set").prop('disabled', true);

		if(postProcess) {
			var source_badge = $('.ticket_details .source-badge-wrap .source')
			var is_refreshed = true;
			if(source_badge.hasClass("collision_refresh")){
				is_refreshed = false;
			}

			source_badge
					.attr('class','')
					.addClass('source ')
					.addClass('priority_color_' + $('.ticket_details #helpdesk_ticket_priority').val())
					.addClass('status_' + $('.ticket_details #helpdesk_ticket_status').val());
			if(!is_refreshed){
				source_badge.addClass('collision_refresh');
			}

			// Source icon update
			var tktSource = $('.ticket_details #helpdesk_ticket_source').val();
			tktSource = defaultTicketSources.indexOf(+tktSource) > -1 ? tktSource : "custom";
			$('.ticket_details .source-badge-wrap .source span').attr('class','').addClass('source_' + tktSource);

			// Update source in title description text 
			var tktSourceName = $('.ticket_details #helpdesk_ticket_source option:selected').text();
            $("#tkt-src-detail").text(tktSourceName);
			refreshStatusBox();
			// itil related method start
			if(is_type_updated || is_status_updated){
				refreshApproval();
				refreshCI();
				refreshOncall();
				refreshRequestedItem();
				if(is_type_updated)
					refreshRelatedTickets();
			}
			afterTicketStatusUpdate(jQuery("#helpdesk_ticket_status").val());
			// itil related method end
		}
		if(editor!=undefined){
			editor.ticket_type = jQuery("#helpdesk_ticket_ticket_type").val();
			jQuery("#edit_sideBarForm #edit_helpdesk_ticket_ticket_type").val(editor.ticket_type);
			jQuery("#edit_sideBarForm #edit_helpdesk_ticket_status").val(jQuery("#helpdesk_ticket_status").val());
			current_department =  jQuery("#ticket_details_sidebar #helpdesk_ticket_department_id").select2("data");
		}
	}

	window.closeCurrentTicket = function (ev) {
		changeStatusTo(TICKET_CONSTANTS.statuses.closed);
		if($('#custom_ticket_form').valid())
		{
				action_attr = $('#custom_ticket_form').attr("action");
			var isSilentClose = ev.shiftKey || false,
				disable_notification = isSilentClose ? "?disable_notification=" + isSilentClose + "&redirect=true" : "?redirect=true";
			disable_notification = disable_notification + "&set_status="+ TICKET_CONSTANTS.statuses.closed;
			$('#custom_ticket_form').attr("action", action_attr + disable_notification);
			$('#custom_ticket_form').submit();
		} else {
			scrollToError();
		}
	}

	var openConversation = function(){ 
		var key = window.location.hash; 
		switch (key){
			case "#reply":
			    $('#ReplyButton').trigger('click');
			    break;
			case "#forward":
			    $('#FwdButton').trigger('click')
			    break;
			case "#add_note":
			    $('#noteButton').trigger('click')
			    break;
		}
	}    

	$(document).on('click.ticket_details','.conversation .dialog-btn',function(){
		var id = jQuery('.conversation_thread form:visible').attr('id')
		jQuery( "#" + id + " ul.dropdown-menu").focus();
	})

	$('body').on('click.ticket_details', '[rel=TicketReplyPlaceholder]', function(ev) {
		ev.preventDefault();
		$(this).hide();
		$('#ReplyButton').click();
	});
	
	// Facebook event binding
	
	$('body').on('click.ticket_details', ".reply-facebook", function(event){
	    $('#ReplyButton').trigger('click');
	    note_id = $(this).data('noteId');
	    requester_name = $(this).data('note-requester-name');
	    $("#fb_form_title").html(requester_name);
	    $("#parent_post_id").val(note_id);
	  });
	
	$('body').on('click.ticket_details', "#facebook-cancel-reply", function(event){
			requester_name = $("#ticket_requester_name").val();
	    $("#fb_form_title").html(requester_name);
	    $('#parent_post_id').val('')
	  });
	
	
	//For showing canned response and solutions

	$('body').on('click.ticket_details', 'a[rel="ticket_canned_response"]', function(ev){
		ev.preventDefault();
		$('#canned_response_show').data('editorId', $(this).data('editorId'));
		var editorId = $('#canned_response_show').data('editorId');
		if ($(".associate-modal").is(":visible") && (editorId === 'tkt-cr-body')) {
			editorId = "child_ticket_ticket_body_attributes_description_html";
			$('#canned_response_show').data('editorId', editorId);
		}
		if (editorId != 'send-tweet-cnt-reply-body' && editorId != 'send-fb-post-cnt-reply-body' && editorId != 'send-mobihelp-chat-cnt-reply-body'){
			$('#'+editorId).data('redactor').saveSelection();
		}
		$('#canned_response_show').trigger('click');
	});

	$('body').on('click.ticket_details', 'a[rel="ticket_solutions"]', function(ev){
		ev.preventDefault();
		$('#suggested_solutions_show').data('editorId', $(this).data('editorId'));
		var editorId = $('#suggested_solutions_show').data('editorId');
		if (editorId != 'send-tweet-cnt-reply-body' && editorId != 'send-fb-post-cnt-reply-body' && editorId != 'send-mobihelp-chat-cnt-reply-body'){
			$('#'+editorId).data('redactor').saveSelection();
		}
		$('#suggested_solutions_show').trigger('click');
	});

	//End

	//Toggling Note visiblity
	$("body").on("click.ticket_details", "#note_vis_dropdown", function(){
		var heightDiff = ($(document).height() - $(this).offset().top) < (jQuery("#toggle_note_dropdown_list").outerHeight() + jQuery("#footer").outerHeight() + $(this).outerHeight());
		$("#toggle_note_dropdown_list").toggleClass("show_on_top",heightDiff);
	});
	$("body").on("click.ticket_details", "#toggle-note-visibility #toggle_note_dropdown_list li", function(e){
		var ele = jQuery(e.target).hasClass("toggle_note_option") ? jQuery(e.target) : jQuery(e.target).closest("li");
		var noteStatusVal = ele.data("filter") == "private";
		jQuery("#toggle_note_value").prop("checked",noteStatusVal).trigger("change");
	});
	$('body').on('change.ticket_details', '#toggle-note-visibility input[type=checkbox]', function(ev){
		var submit_btn = $(this).closest('form').find('.submit_btn');
		var note_dropdown = jQuery("#toggle_note_dropdown_list");
		var ele;
		if($(this).is(':checked')) {
			ele = note_dropdown.find("li[data-filter='private']");
			submit_btn.find('[rel=text]').text(submit_btn.data('defaultText'));
			$(this).val(1);
		} else {
			ele = note_dropdown.find("li[data-filter='public']");
			submit_btn.find('[rel=text]').text(submit_btn.data('publicText'));
			$(this).val(0);
		}		
		note_dropdown.find("li,li a").removeClass("active");
		ele.addClass("active").find("a").addClass("active");
		jQuery("#note_vis_dropdown").find("span").text(ele.find(".note_type").text());//Updates the selected text
		jQuery("#note_vis_dropdown .note_icon").removeClass("ficon-private ficon-public").addClass("ficon-"+ele.data("filter"));//Updates the selected icon
		jQuery("#toggle_note_value_hidden").val($(this).val());
	});
	//End
	$('body').on('click.ticket_details', '[rel=close_ticket_btn]', function(ev){
		closeCurrentTicket(ev);
		return false;
	});

    $('body').on('click.ticket_details', '[rel=custom-reply-status]', function(ev){
      jQuery("input[type='file'][id*='_file']").prop("disabled", true);
      ev.preventDefault();
      ev.stopPropagation();
      
      jQuery('body').click();

      var new_status	= $(this).data('statusVal'),
      		noteForm	= $(this).parents('form'); 
      changeStatusTo(new_status);
      handleSendAndSet(new_status);
      $('#send_and_set').data('val', ($(this).data('statusVal')));

      $('#send_and_set_for_br').val($(this).data('statusVal'));

      noteForm.trigger('submit');
    });

    function handleSendAndSet(statusVal){
	  	var resolved_or_closed = [TICKET_CONSTANTS.statuses.resolved, TICKET_CONSTANTS.statuses.closed].include(statusVal);
	  	$("#send_and_set").prop('disabled', !resolved_or_closed);
  	}

	// Scripts for ToDo List
	$('body').on('keydown.ticket_details', '.addReminder textarea', function(ev) {
		if(ev.keyCode == 13){
			ev.preventDefault();
			if(trim($(this).val()) != '') $(this).parents('form').submit();
		}
	});

	$('body').on('click', '.reminder_check', function () {
		console.log('asda');
		$(this).parent().addClass('disabled');
	});

	$(document).ready(function () {
		//Binding the Reply/Forward/Add Note buttons
		$('body').on('click.ticket_details', '[rel=note-button]', function (ev) {
			if (!$(this).parent().parent().hasClass('dropdown-menu')) {
				ev.preventDefault();
				ev.stopPropagation();
			}
			if($(this).data('note-type') === 'note' && !$(this).data('domain-based-filter')){
				addNoteAgents();
			}

			// show/hide "Include satisfaction survey" checkbox if survey available (while composing mail for reply/forward)
			swapEmailNote('cnt-' + $(this).data('note-type'), this);
			privateApiAjax({
				url: API_V2_PATH + '/surveys/show_survey_checkbox',
				contentType: "application/json",
				type: 'get',
				data: { ticket_id: window.location.pathname.replace(/^\D+/g, '') },
				success: function (response) {
					if (response.survey) {
						jQuery('.send-csat-survey').show();
					} else {
						jQuery('.send-csat-survey').hide();
					}
				}
			});
		});

		// Auto open redactor field based on hash param in the url
		setTimeout(openConversation, 200);
	});

	$('body').on('click.ticket_details', '[rel=review-button]','[id=ReviewButton]', function(ev) {
		if(confirm("Do you want to send request for App review?")) {
			$("#HelpdeskReviewNotes").submit();
		}
		ev.preventDefault();
		ev.stopPropagation();
	});
	//ScrollTo the latest conversation

	if (updateShowMore()) updatePagination();

	//Previous Next Buttons request
	$.getScript("/helpdesk/tickets/" + TICKET_DETAILS_DATA['displayId'] + "/prevnext");

	$('#twitter_handle').change();

	// MOVE TO !PATTERN
	$('body').on('change.pattern', '.selected_to_yellow [type=radio], .selected_to_yellow [type=checkbox]', function(ev) {
		$(this).parents('.selected_to_yellow').find('.stripe-select').removeClass('stripe-select');
		$(this).parents('td').first().toggleClass('stripe-select', $(this).prop('checked'));
	});

	// Capturing the Unload and making sure everything is fine, before we let the 
	$(window).on('unload.ticket_details',function(e) {
		var messages = [];
		if ($('#custom_ticket_form .error:input').length > 0 ) {
			messages.push('There are errors in the form.');
		}
		
		if (TICKET_DETAILS_DATA['updating_properties']) {
			messages.push('Unsaved changes in the form');
		}

		if (TICKET_DETAILS_DATA['draft']['hasChanged'] && dontSaveDraft == 0) {
			autosaveDraft();
		}

		if (messages.length > 0) {
			var msg = '';
			$.each(messages,function(str) {
				msg += str + "\n";
			});

			e = e || window.event;
			if (e) {
				e.returnValue = msg;
			}

			return msg;
		}
	});
	var findWhereToScroll = function() {
		var element = $(window.location.hash);
		if (element.length) {
			$.scrollTo(element);
		} else {
			//If it is a note, expand all notes
			if (window.location.hash.substr(0,5) == '#note') {
				$.scrollTo('#show_more');
			} else if(TICKET_DETAILS_DATA['scroll_to_last']) {
				$.scrollTo('[rel=activity_container] .conversation:last');
			}
		}
	}

	setTimeout(findWhereToScroll, 200);

	(function(){
		var tkt_prop = $('#TicketProperties .content');
		tkt_prop.append("<div class='sloading loading-small loading-block'></div>");
        tkt_prop.load(tkt_prop.data('remoteUrl'), function(){
            tkt_prop.data('remoteUrl', false);

			$('body').on('change.ticket_details', '#custom_ticket_form', function(ev) {
				if (!dontAjaxUpdate) 
				{
					TICKET_DETAILS_DATA['updating_properties'] = true;
					$(ev.target).data('updated', true);
					if($(ev.target).data('valueCleared')) {
						$(ev.target).data('valueCleared', false);
					}
					$('#custom_ticket_form').data('updated', true);
				}
				dontAjaxUpdate = false;
			} );
			trigger_event("sidebar_loaded",{name: "ticket_properties", dom_id: "#TicketProperties"});
			window.sidebarLoaded = true;
        });	
	})()
	
	trigger_event("ticket_view_loaded",{});

// itil related method - start
refreshApproval = function(){
	$.ajax({
		url: TICKET_DETAILS_DATA['approval_refresh_url'],
		success: function(response) {
			$('#approval').html(response);
			if(window.isRequestType($('#helpdesk_ticket_ticket_type').val())){
				$('#approvalTab').parent().show();
				$("#approval").html(response);
				$("#associate_container").find(".associate_problem, .change_cause_incident , .project-seperator , .associate_project").hide();	
			}
			else{
				$('#approvalTab').parent().hide();
				$('#approval').html('');
				$("#associate_container").find(".associate_problem, .change_cause_incident , .project-seperator , .associate_project").show();
			}
		}
	})
}
refreshOncall = function() {
	$.ajax({
		url: '/itil/tickets/' + TICKET_DETAILS_DATA.displayId + '/view_tab?tab_type=oncall',
		success: function(response) {
			var isIncident = $('#helpdesk_ticket_ticket_type').val() == "Incident";
			$('#oncallTab').parent().toggle(isIncident);
			$('.oncall-sidepane').toggle(isIncident);
			$('#oncall').html(isIncident ? response : '');
		}
	})
}
refreshCI = function(){
	$.ajax({
		url: TICKET_DETAILS_DATA['ci_refresh_url'],
		success: function(response) {
			$('#ci').trigger('refresh-ci-tab');
			$('#ci').html(response);
			$('#ciTab').parent().show();
			var ci_size=jQuery("#cmdb-request-container .cmdb_requests tr").size();
			if(ci_size == 0)
				$('#ciCount').hide();
			else
				$('#ciCount').html(" (" + ci_size + ")").removeClass('hide').show();
		}
	})
}
refreshRelatedTickets = function(){
	$.ajax({
	url : TICKET_DETAILS_DATA['related_tickets_url'],
	success: function(response){		
			$('#related_tickets').html(response);
			var ticketTabName, relatedTicketsClass;
			ticketTabName = I18n.t("js_translations.ticket_details_page.related_tickets");
			relatedTicketsClass = "icon-link seq-tickets";
			if($('#related_ticketsTab').length == 0){
				var ticket_id = window.location.pathname.replace(/^\D+/g, '');
				var span = jQuery('<span>').html(ticketTabName);
				span.append(jQuery('<span>').addClass('hide').attr('id', "related_ticketsCount").text(" (0)"));
				var anchor_tag = jQuery("<a>").attr({href: "#related_tickets", class: relatedTicketsClass, id: "related_ticketsTab",
				"data-remote-load" : "/itil/tickets/"+ ticket_id + "/view_tab?tab_type=related_tickets"});
				anchor_tag.append(span);
				var li = jQuery("<li>").append(anchor_tag);
				jQuery("#ticket_tabs li:visible:first").before(li);
			}else{
				jQuery("#related_ticketsTab").contents().filter(function() {
            		return this.nodeType == 3;
	        	}).replaceWith(ticketTabName);
				$('#related_ticketsTab').parent().show();
			}
			$('#related_ticketsCount').addClass("hide").text(" (0)");
			$('#related_tickets').removeAttr('style');
	}	
	})	
}
simpleRefreshRelatedTicketsTab = function(){
	$.ajax({
		url : TICKET_DETAILS_DATA['related_tickets_url'],
		success: function(response){
			$('#related_tickets').html(response);
		}
	})
}
afterTicketStatusUpdate = function(statusVal){
	if(statusVal != ticketStatus && (statusVal == TICKET_CONSTANTS.statuses.closed || ticketStatus == TICKET_CONSTANTS.statuses.closed)){
		jQuery("#tasks").load(TICKET_DETAILS_DATA['task_refresh_url']);
	}
	ticketStatus = statusVal;
}

if(!window.isRequestType(TICKET_DETAILS_DATA['ticket_type'])){
	$('#approvalTab').parent().hide();
	$('#requested_itemsTab').parent().hide();
}
if(TICKET_DETAILS_DATA['ticket_type'] != "Incident"){
	$('#oncallTab').parent().hide();
	$('.oncall-sidepane').hide();
}

// if(TICKET_DETAILS_DATA['ticket_type'] == "Service Request"){
// 		// $('#related_ticketsTab').parent().hide();
// 	}
refreshRequestedItem = function(){
	$.ajax({
		url: TICKET_DETAILS_DATA['requested_item_refresh_url'],
		success: function(response){
			$('requested_items').html(response);
			if($('#helpdesk_ticket_ticket_type').val() == 'Incident' || $('#helpdesk_ticket_ticket_type').val() == 'Alert'){
				$('#requested_itemsTab').parent().hide();
				$('#requested_items').html('');
			}
			else{
				$('#requested_itemsTab').parent().show();
				$('#requested_items').html(response);
				$('#requested_itemsCount').html(" (" + jQuery("#requested_items").find('div.info_container').size() + ")");
			}
		}
	})
}
swap_notification_status = function(_id,_evt){
	var opt_map = {
		"enable" : '/itil/tickets/'+ _id + '/drop_notifications',
		"disable" : '/itil/tickets/'+ _id + '/record_notifications' 
	};
	var _sts = $(_evt).hasClass('active')? "disable": "enable" ;
	var aws_tooltip=$(_evt).parents('.aws_notify_cont');
	$.ajax({
		url: opt_map[_sts],
		type: "post",
	});
	$(_evt).toggleClass('active');
	$(".aws_resume_message").toggle();
	aws_tooltip.attr('title',aws_tooltip.attr('data-'+_sts+'-tip'));
}
aws_resume_alerts = function(){
	$(".clound_nt_icon").trigger('click');
}

triggerAssetImpactChanges = function(priority, impact) {
	jQuery('#custom_ticket_form #helpdesk_ticket_priority').val(priority).change();
	jQuery('#custom_ticket_form #helpdesk_ticket_impact').val(impact).change();
	refreshStatusBox();
	jQuery('.ticket_details .source-badge-wrap .source')
		.attr('class','')
		.addClass('source ')
		.addClass('priority_color_' + priority)
		.addClass('status_' + jQuery('.ticket_details #helpdesk_ticket_status').val());
}

// itil related method - end

};


TICKET_DETAILS_CLEANUP = function() {
  // if($('body').hasClass('ticket_details')) return;
	$("#TicketProperties select.dropdown, #TicketProperties select.dropdown_blank, #TicketProperties select.nested_field, body.ticket_details select.select2").expire();
	$('body.ticket_details [rel=tagger]').expire();
	jQuery('body').off('click.ticket_details')
    				.off('change.ticket_details')
    				.off('mouseover.ticket_details')
    				.off('mouseout.ticket_details')
    				.off('mouseenter.ticket_details')
    				.off('mouseleave.ticket_details')
    				.off('keydown.ticket_details')
    				.off('keyup.ticket_details')
    				.off('change.ticket_details')
    				.off('submit.ticket_details')
    jQuery(window).off('unload.ticket_details');
    jQuery('body').removeClass('ticket_details');

	jQuery(document).off(".ticket_details")
    trigger_event("ticket_view_unloaded",{});

	var custom_events = [
		"time_entry_deleted",
		"time_entry_created",
		"time_entry_started",
		"time_entry_stopped",
		"time_entry_updated",
		"todo_created",
		"todo_completed",
		"note_created",
		"note_updated",
		"ticket_fields_updated",
		"scenario_executed",
		"ticket_show_more",
		"ticket_view_loaded",
		"ticket_view_unloaded",
		"sidebar_loaded",
		"watcher_added",
		"watcher_removed"
	];

	for(var i=0; i<custom_events.length ; i++){
		jQuery(document).off(custom_events[i]);
	}


};
window.App.Tickets.TicketDetail = {
	inlineError: false,
	inlineErrorMessage: '',
	setInlineMessage: function (status, msg) {
		this.inlineError = status;
		this.inlineErrorMessage = msg;
	},
	onVisit: function (data) {
		App.Tickets.Merge_tickets.onVisit();
		!TICKET_DETAILS_DATA.collabInited && this.initCollaboration();
	},
	initCollaboration: function(){
		if(typeof App.CollaborationUi !== "undefined") {
			App.CollaborationUi.askInitUi();
			if(jQuery("#collab-btn").hasClass("hide")){
				jQuery("#collab-btn").removeClass("hide");
			}
		} else {
			var collab_btn = jQuery("#collab-btn");
			if(collab_btn.length) {
				collab_btn.addClass("hide");
				console.info("Did not start collaboration. CollaborationUi script was not loaded.");
			}
		}
	},
	onLeave: function() {
		App.Tickets.Merge_tickets.onLeave();
		
		if(!!App.CollaborationUi && typeof App.CollaborationUi.unbindEvents === "function") {
			App.CollaborationUi.unbindEvents();
		}

		// turn off events hooked for team-huddle while navigating away
		jQuery(window).off('resize.collab-resize scroll.collab-resize');
	}
};

jQuery(document).on('click', '.freshdesk_quote .q-marker', function(){
  var _container = jQuery(this).parents('.details');
  var _fd_quote = jQuery(this).parents('.freshdesk_quote')
  if (_fd_quote.data('remoteQuote')){
    var _note_id = _container.data('note-id');
    var _messageDiv = _container.find('div:first');
    var options = {"force_quote": true};
    jQuery.ajax({
      url: '/helpdesk/tickets/'+encodeURIComponent(TICKET_DETAILS_DATA["displayId"])+'/conversations/full_text',
      data: { id: _note_id },
      success: function(response){
        if(response!=""){
          _messageDiv.html(response);

          quote_text(_messageDiv, options);

        }
        else {

          _container.find('div.freshdesk_quote').remove();
		
        }
      }
    });
  }
});
})(jQuery);

// solution and canned insert fns

insertSolArticleToEditor = function(event, ticketId, options) {
	var target = jQuery(event.currentTarget);
	var select = target.attr('data-type');
	var solId = target.attr('data-article-id');
	var url = target.attr('data-article-url');
	var title = target.attr('data-article-title');
	var isMlSuggestedItem = target.attr('data-article-isMlSuggestedItem') === "true";
	options = options || {};

	if(select == 'link'){
		insertLink(url, title, options.editorId);
	} else {
		handleSolutionDetail(solId, options.editorId);
	}

	var mlFeedbackData;
	if (options.hasPredictiveIntelOn) {
		if (isMlSuggestedItem) {
			mlFeedbackData = { freddy_feedback_type: 'INDIVIDUAL_POSITIVE' }
		} else {
			mlFeedbackData = { freddy_feedback_type: 'NON_SUGGESTED_INDIVIDUAL_POSITIVE' }
		}
	}

	callApiWhenIdle(function() {
		incrementSolInsertCount(solId, ticketId, mlFeedbackData);
	});

	return false;
}

function insertLink(url, title, editorId){
	var $element = jQuery("#"+editorId);
	var $redactor = $element.data('redactor');


	var userSelection = $redactor.getSelection(),
			selectedText = userSelection.toString ? userSelection.toString() : userSelection.text;

	if(selectedText){
		$element.getEditor().focus();
	} else {
		selectedText = title
		$redactor.focusOnCursor();
	}

	var randomIdForLink = Date.now();
	var link = jQuery('<a/>').attr(
							{ href: url,
								id: randomIdForLink,
								target: '_blank',
								rel: 'noreferrer noopener',
								style: 'font:inherit;' // if this is not there, when inserting between text with different font and size, link is pasted with some default css.
							}).text(selectedText);

	$redactor.execCommand('inserthtml', link.get(0).outerHTML);
	$redactor.syncCode();

	animateScrollToEditor(randomIdForLink);
}

function handleSolutionDetail(sol_id, editorId){
	jQuery.ajax({	type: 'GET',
		url: '/helpdesk/tickets/get_solution_detail/'+sol_id,
		success: function(value) {
			insertSolutionContent(value, editorId)
		},
		error: function() {
			toastr.error(I18n.t("js_translations.common.something_went_wrong"));
		}
	});
	return true;
};

function insertSolutionContent(value, editorId) {
	var $element = jQuery("#"+editorId);

	if($element) {
		insertOnCursorPositionAndScroll($element, value);
	}
}

function insertOnCursorPositionAndScroll(element, value) {
	var randomId = Date.now();
	// insert content to editor and add new line at end and scroll to it.
	element.data('redactor').insertOnCursorPosition('inserthtml',value + "<div id=" + randomId + "></div>");
	element.getEditor().focus();

	animateScrollToEditor(randomId);
}

function incrementSolInsertCount(article_id, ticket_id, feedbackData){
	if(jQuery("#show_more").hasClass("hide"))
		note_position = jQuery("#all_notes .conversation").length;
	else
		note_position = jQuery("#all_notes .conversation").length + parseInt(jQuery("#show_more .count_number.not_on_loading").text());

	callApiWhenIdle(function() {
		privateApiAjax({
			url: API_V2_PATH + '/solutions/articles/'+article_id+'/increment_insert_count?position='+note_position+'&tkt_id='+ticket_id,
			data: ItilUtil.protoJSONStringify(feedbackData),
			type: 'PUT'
		});
	})
}

function animateScrollToEditor(elementId) {
	if (!window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
		jQuery('html, body').animate({
			scrollTop: jQuery("#TicketForms .request_panel:visible").offset().top - 100
		}, 250, 'linear', function() {
			// to scroll inside the editor
			jQuery("#TicketForms .request_panel:visible .redactor_editor").animate({
				scrollTop: jQuery("#" + elementId).position().top - 50
			}, 200, 'linear');
		});
	}
}

function openTktEditorIfNotOpened() {
	var openEditor = jQuery("#TicketForms .request_panel:visible");

	var openEditorOptions = {
		'cnt-reply' : { 
			type: 'reply',
			editorId: 'cnt-reply-body'
		},
		'cnt-note' : {
			type: 'note',
			editorId: 'cnt-note-body'
		},
		'cnt-fwd' : {
			type: 'fwd',
			editorId: 'cnt-fwd-body'
		}
	}

	if (openEditor.length && openEditorOptions[openEditor.attr("id")]) {
		return openEditorOptions[openEditor.attr("id")];
	} else {
		for (var key in openEditorOptions) {
			if (jQuery("#TicketPseudoReply [rel=note-button][data-note-type='" + openEditorOptions[key]['type'] + "']").length) {
				jQuery("#TicketPseudoReply [rel=note-button][data-note-type='" + openEditorOptions[key]['type'] + "']").trigger('click');
				return 	openEditorOptions[key];
			}
		}
	}
}

function giveNegativeFeedbackSolCanned(selector, type, traceId) {
	var feedbackButtonDom = jQuery(selector);
	feedbackButtonDom.addClass("is-sending-feedback");
	feedbackButtonDom.text(I18n.t("js_translations.freddy_tkt_suggestions.feedback_thank"));

	var data = { "feedbacks": {} };
	if (type === 'solutionArticles') {
		data["feedbacks"]["SA"] = {
			"feedback_type" : "ALL_NEGATIVE"
		}
	} else if (type === 'cannedResponses') {
		data["feedbacks"]["CR"] = {
			"feedback_type" : "ALL_NEGATIVE"
		}
	} else if (type === 'similarIncidents') {
		data["feedbacks"]["SI"] = {
			"event_type" : "similar_incident_agent_vote",
			"trace_id" : traceId
		}
	}

	privateApiAjax({
		url: API_V2_PATH + '/tickets/' + TICKET_DETAILS_DATA.displayId + '/suggestion_feedback',
		type: 'PUT',
		data: ItilUtil.protoJSONStringify(data),
		dataType: "json"
	});

	setTimeout(function() {
		feedbackButtonDom.hide();
		TICKET_DETAILS_DATA["hide-"+type+"-feedback-button"] = true;
	}, 1000);
}

function addAttachmentsToReply(attachments){
	for(i = 0;i < attachments.length;i++){
		var attachment_body = jQuery('<div class="item"><a href="#" class="removefile attachment-close" onclick="jQuery(this).parent().remove(); return false;"></a><a class="attachment-title" href="#">' +jQuery(attachments[i]).find('a').text().trim()+'</a><input type="hidden" value="" name="" class="ca" /></div>');
		if (jQuery(attachments[i]).hasClass('cloud-attachment')){
			var attachmentJson = { 'link': jQuery(attachments[i]).find('a').attr('href'), 'name': jQuery(attachments[i]).find('a').text().trim(), 'provider': jQuery(attachments[i]).data('provider')}
			attachment_body.find('.ca').attr({
				'value': ItilUtil.protoJSONStringify(attachmentJson),
				'name': "cloud_file_attachments[]"
			});
		} else{
			attachment_body.find('.ca').attr({
				'value': jQuery(attachments[i]).data("attachment-id"),
				'name': "shared_attachments[]"
			});
		}
		jQuery('.request_panel:visible .shared_attachment_list').append(attachment_body);
	}
	jQuery(".request_panel:visible .a-count").html(jQuery(".shared_attachment_list").children(":visible").size());
}

function insertConversationAsReply(target, ticketId, editorId){
	var parent = target.closest(".conversation")
	var value = parent.find(".conv-description").children().not(".quote").html()
	insertSolutionContent(value, editorId);
	jQuery('.request_panel:visible .attachments').show()
	var attachments = parent.find(".attachment")
	addAttachmentsToReply(attachments);
}

// solution and canned insert fns end
// use a setTimeout polyfill when moving to ember
function callApiWhenIdle(callback) {
	if ('requestIdleCallback' in window) {
		window.requestIdleCallback(callback, { timeout: 10000 });
	} else {
		setTimeout(callback, 100);
	}
}
