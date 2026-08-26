/*
 * @author venom
 * Portal specific ui-elements initialization scripts
 */
 
!function( $ ) {
	var portal_user = '';
	$(document).ready(function(){
		jQuery.extend(jQuery.validator.messages, {url: "Please enter a valid URL. Ex. 'http://example.com'"});
		if ((portal['preferences']['nonResponsive'] == "true") || Modernizr.mq('only screen and (min-width: 980px)')) {
			layoutResize(".main", ".sidebar")
		}
		window.portal_user = $('#helpdesk_ticket_email').val();
		if(jQuery('#helpdesk_ticket_department_id').get(0) && jQuery('#helpdesk_ticket_department_id').get(0).options && jQuery('#helpdesk_ticket_department_id').get(0).options.length == 0){
			$('#helpdesk_ticket_department_id').attr("disabled","disabled");
			$('.department-label, #helpdesk_ticket_department_id').removeClass("required");
			if (Modernizr.mq('only screen and (min-width:1024px)'))
			    $('#helpdesk_ticket_department_id').select2({minimumResultsForSearch: 10});
			else
			    $('#helpdesk_ticket_department_id').select2('destroy');
		} 	

	// summary request accordion
	var allAccordion = jQuery('#req-summary-accordion .item-content').addClass("display-none");
 	jQuery('.item-content:eq(0)').addClass("display-block").removeClass("display-none");
 	jQuery('.item-head:eq(0)').addClass("active");
	PortalUtil.setViewMoreWithAutoHeight('.catalog-fields-table .short_desc', { collapsedHeight: 40 });
  	jQuery('#req-summary-accordion .item-head').click(function() {
  	allAccordion.addClass("display-none").removeClass("display-block");
    jQuery(this).next('.item-content').addClass("display-block").removeClass("display-none");
    jQuery(this).addClass('active');
	PortalUtil.setViewMoreWithAutoHeight('.catalog-fields-table .short_desc', { collapsedHeight: 40 });
  });

		
	});
	

	$(function () {

		"use strict"

		// USED in New ticket form
		// Event for fetching agents based on the groups present
		$(document).on('change', "#helpdesk_ticket_group_id, #itil_change_group_id", function(e){
		    	var formId = jQuery(this).closest('form').attr('id'),
		    		url = "/helpdesk/commons/group_agents/" + $(this).val(),
		    		_agent_ui, workspace_el_selector, workspace_query_param_prefix;
		    	if(formId === "new_helpdesk_ticket") {
		    		_agent_ui = $("#helpdesk_ticket_responder_id");
		    		workspace_el_selector = '#helpdesk_ticket_workspace_id';
		    		workspace_query_param_prefix = "?";
		    	}
		    	else {
		    		_agent_ui =	$("#itil_change_owner_id");
		    		url = url + "?module_type=change";
		    		workspace_el_selector = "#itil_change_workspace_id";
		    		workspace_query_param_prefix = "&";
		    	}

		    	if(!_agent_ui.get(0)) return;

				if(window.portal) {
					var esm_info = window.portal.workspace_data,
						workspace_id = jQuery(workspace_el_selector).val();
					if(!workspace_id){
						workspace_id = esm_info.single_workspace ? esm_info.primary_ws_id : esm_info.global_ws_id;
					}
					url = url + workspace_query_param_prefix + 'workspace_id=' + workspace_id;
				}

		      	_agent_ui.html("<option value=''>...</option>");

		      	$.get(url,
		      		function(data){
		      			_agent_ui.html(data);
		      			if (typeof businessRulesFormValidator !== "undefined" && businessRulesFormValidator){
		      				businessRulesFormValidator.executeBusinessRules();
		      			}
		      		});
		    });
		// USED in New ticket form		    
		// Checking if the email is already present in the system
    	// If email is new requester then a "name" field will be shown to the user as an optional input in the request form
	    $("#helpdesk_ticket_email").focusout(function(){
	    	var $this = $(this),
				ticket_email = $this.val(),
				email_path = $this.data("checkEmailPath"),
				toggle_name = function(enable){ 
					var _name_div = $("#name_field").find("input")
										.attr("disabled", !enable).parent()
					if(enable)
						_name_div.slideDown()
					else
						_name_div.slideUp()
				}

			if(email_path == "") return
			window.portal_user == ticket_email ? $('#ci_list_drop').show() : $('#ci_list_drop').hide();
			if(ticket_email.isValidEmail()){				
				$this.addClass("loading-right")

				$.ajax({ url: email_path+"?v="+ticket_email,
				  	success: function(data){
				  		var department_list = data.user_departments
				  		var dept_drop_down =$('#helpdesk_ticket_department_id').get(0);
				  		if(dept_drop_down && dept_drop_down.options){
					  		dept_drop_down.options.length = 0;
					  		if(!$.isEmptyObject(department_list))
					  		{
						  		$('#helpdesk_ticket_department_id').removeAttr("disabled");
						  		$('.department-label, #helpdesk_ticket_department_id').addClass("required");
						  		$('#helpdesk_ticket_department_id').empty();
					  			
						  		for(var dept in department_list){
						  			dept_drop_down.options[dept_drop_down.options.length] = new Option(department_list[dept], dept);
						  		}
						  	}
						  	else
						  	{
						  		$('#helpdesk_ticket_department_id').attr("disabled","disabled");
						  		$('.department-label, #helpdesk_ticket_department_id').removeClass("required");
	 	 					}
	 	 					if (Modernizr.mq('only screen and (min-width:1024px)'))
							    $('#helpdesk_ticket_department_id').select2({minimumResultsForSearch: 10});
							else
							    $('#helpdesk_ticket_department_id').select2('destroy');
						}
					  	$this.removeClass("loading-right")
					    toggle_name(!data.user_exists)
					}
				})
			}else{
				toggle_name(false)
			}
		})

		// USED in New ticket form and Add cc email for ticket details page
		var _static_cc_emails_opts = {
			data: [],
			multiple: true,
			tokenSeparators: [",", " "],
			formatNoMatches: function () { return I18n.t('js_translations.portal.add_multiple_cc'); },
			createSearchChoice: function(term, data) {
									if(jQuery(data).filter(function() { return this.text.localeCompare(term)===0; }).length===0) { 
										if(term.isValidEmail())
											return {id:term, text:term}
									} 
								},
		    initSelection: 	function (element, callback) {
						        var data = [];	        
						        $(element.val().split(",")).each(function(i, term) {
						            data.push({id: term, text: term});
						        });
						        callback(data);
						    }
		}
		// This is used in the place when the user can cc anybody
		$("input#cc_emails").select2(_static_cc_emails_opts)

		var _closed_list_cc_emails_opts = {
			tokenSeparators: [",", " "],
			formatNoMatches: function () { return ""; }
		}
		// This is used in the place when the user can cc only people from his company
		$("select#cc_emails").select2(_closed_list_cc_emails_opts)

		$("select.custom-select").livequery(function(){			
			$(this).select2($.extend({ minimumResultsForSearch: 10, allowClear: true }, $(this).data()))
		})

		// Hacks for overriding Bootstrap defaults
		// Changing the default loading button text
		$.fn.button.defaults = { loadingText: I18n.t('js_translations.portal.please_wait') }


		// To show forgot password if its available in the page
		if(/forgot_password/.test(window.location.hash))
			$("#forgot_password").trigger('click')

		
		// Page search autocompelete
		window['portal-search-boxes'] = $( "input[rel=page-search]" )
		if(window['portal-search-boxes'].get().length > 0){
			$("body").addClass("portal_page_search");
			window['portal-search-cache'] = {}
			window['portal-search-boxes'].autocomplete({
	        	minLength: 2,
	        	source: function( request, response ) {
	                var term = request.term.trim(),
	                	$element = this.element,
	                	cache = window['portal-search-cache'],
	                	url = $element.parents('form:first').attr('action') || "/support/search.json"

	                if( term in cache || term == '' ) {
	                    response( cache[ term ] )
	                    return
	                }
	                request['web']	= true;
	                request['max_matches'] = $element.data("maxMatches")

	                $.getJSON(url, request, function( data, status, xhr ) {
						window['portal-search-cache'][ term ] = data
						response( data )
	                });
	            },
	            focus: function( event, ui ) { event.preventDefault() }
	        })
	        .on( "autocompleteselect", function( event, ui ) {
                if($.type(ui.item.module_url) !== "undefined"){
                    window.location = ui.item.module_url+"?term="+encodeURIComponent(ui.item.term)
                }
                else if($.type(ui.item.type) !== "undefined" && ui.item.type === "ARTICLE" && $.type(ui.item.target) !== "undefined" && ui.item.target.length){
                    //Handling special case here for external article url redirection to new tab
                    return;
                }
                else{
                    window.location = ui.item.url
                }
	       	} )
			
			window['portal-search-render-ui'] = function( ul, item ) {
				if($.type(item.module_type) != "undefined"){
					return $("<li>").addClass("heading").append("<span class='ficon-"+item.module_type+"'></span>"+item.heading).appendTo( ul );
				}
				else if($.type(item.module_url) != "undefined"){
					var total = item.total;
					if(total > 5){
						return $("<li>").addClass("view_all").append("<a href = '"+item.module_url+"?term="+encodeURIComponent(item.term) +"' >View all</a>").appendTo( ul );
					}
					return $("<li>").addClass("hide");
				}
				else{
					if($.type(item.v2) != "undefined"){
						ul.addClass("v2_ul");
						if($.type(item.id) != "undefined"){ //Ticket items v2
							return $( "<li>" )
			                .data( "item.autocomplete", item )
			                .append("<span class='ficon-dot'></span><a href='"+item.url+"'>" + item.title + "</a><span class='ticket_id'> #"+ item.id +"</span>")
			                .addClass(item.type.toLowerCase()+'-item')
			                .appendTo( ul )
						}
						else{ //Solution items v2
							return $( "<li>" )
			                .data( "item.autocomplete", item )
			                .append("<span class='ficon-dot'></span><a href='"+item.url+"' target='"+item.target+"'>" + item.title + "</a> <span class='label label-small label-light'>"+item.group+"</span>")
			                .addClass(item.type.toLowerCase()+'-item')
			                .appendTo( ul )
						}
					}
					else{ // V1 Display items
						return $( "<li>" )
		                .data( "item.autocomplete", item )
		                .append("<a href='"+item.url+"'>" + item.title + "</a> ")
		                .append('<span class="label label-small label-light">'+ item.group +'</span>')
		                .addClass(item.type.toLowerCase()+'-item')
		                .appendTo( ul )
					}
				}
	        }

			$.each(window['portal-search-boxes'], function(i, searchItem){
				$(searchItem).data( "autocomplete" )._renderItem = window['portal-search-render-ui']
			})
    	}

        // mobile search box focus style
        if (Modernizr.mq('only screen and (max-width: 768px)')) {
			$(".help-center input[rel='page-search']").focus(function () {
				$(".hc-search").addClass("onfocus-mobile")
				$(".hc-nav").hide('fast')
			}).blur(function(){
		    	$(".hc-search").removeClass("onfocus-mobile")
		    	$(".hc-nav").show()
			})
		}


		// Recapcha fix for multiple forms
		// Fix for reCapcha !!! should be removed if it is removed
		window['portal-recaptcha'] = $('.recaptcha-control')

        if( window['portal-recaptcha'].length > 1){			
	    	$.each(window['portal-recaptcha'], function(i, item){
	    		if(i > 0){
		    		$(item).find("#recaptcha_widget_div")
		    			.show()
		    			.html(window['portal-recaptcha']
		    				.first()
		    				.find("#recaptcha_widget_div")
		    				.clone(true, true))
		    	}
	    	})
	    }

	    // ITIL Related JS events starts here
	    
	    $("#prev_announcement").click(function() {
	    	var visible = $('.announcement_cls:visible');
	    	
	    	if(visible.attr('id') != 'announcement_1')
	    	{
	    		visible.addClass('hide');
	    		visible.prev().removeClass('hide');
	    		$('#next_announcement').removeClass('disabled');
	    	}
	    	if($('.announcement_cls:visible').attr('id') == 'announcement_1')
	    	{
	    		$('#prev_announcement').addClass('disabled');
	    	}
	    });

	    $("#next_announcement").click(function() {
	    	var visible = $('.announcement_cls:visible');
	    	var total_count = $(this).attr('total_count');

	    	if(visible.attr('id') != 'announcement_'+total_count)
	    	{
	    		visible.addClass('hide');
	    		visible.next().removeClass('hide');
	    		$('#prev_announcement').removeClass('disabled');
	    	}
	    	if($('.announcement_cls:visible').attr('id') == 'announcement_'+total_count)
	    	{
	    		$('#next_announcement').addClass('disabled');
	    	}
	    });

	    // ITIL Related JS events ends here

	    // Page specific script invocations
	    switch(portal['current_page_name']){
	    	case 'ticket_view':
			    // Tickets quoted text auto adjust
			    $.each($('.p-desc'), function(i, item){
			    	$(item).find(".freshdesk_quote").first().before("<span class='btn btn-quoted'></span>")
				})

				$("body").delegate(".btn-quoted", "click.show.quoted_text", function(){
					$(this).parent().find(".freshdesk_quote").toggle();
				})
			case 'article_view':
				if(!($("#voting-container").data('user-id'))) {
					
					// Handling Voting Container using JS is applicable only for Guest users.
					$("#article_thumbs_up, #article_thumbs_down").click( function() {
						localStorage["vote_" + $(this).data('article-id') ] = true;
					});

					if(localStorage["vote_" + $("#voting-container").data('article-id') ]) {
						$("#voting-container").remove();
					}
				}
				highlight_code();
				break;
			case 'topic_view':
				highlight_code();
				$('.p-desc *').css('position', '');
			break;
	    }

	    $("div.agent_view, div.agent_actions").on('hover',function(ev){
	    	ev.preventDefault();
	    	$(".agent_actions").toggle();
	    })

	    $('input[data-suggestions]').livequery(function(){
	    	$(this).fresh_suggestion();
	    })
	})
	
    // Solution Articles anchor tag click
    jQuery('.single-article-main a[href^="#"]').click(function(e){
    	e.preventDefault();
      	highlightHashLink(jQuery(".content.single-article-main"), e.currentTarget.href.split('#')[1]);
    });

}(window.jQuery);