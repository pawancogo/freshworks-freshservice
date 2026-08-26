jQuery(document).on("click", '.action_assign', function(ev) {
        ev.preventDefault();

        selected_item = jQuery(this);

        if (selected_item.hasClass('active')) {
            hideActiveMenu();
            return false;
        }
        var selected_action = jQuery(this).data("value");

        full_menu = selected_item.parent().parent();
        full_menu.addClass('loading');

        ticket_id = full_menu.data('parent').data('object-id');
        agent_user_id = selected_item.data('agent-id');
        assign_action = selected_item.data('assign-action');
        new_value = selected_item.data('value');
        new_text = selected_item.data('text') || selected_item.clone().children().remove().end().text(); // safe get
        new_token = selected_item.data('token');
        var payload = {};
        if(PAGE == "tickets"){
            payload.url = window.API_V2_PATH + "/tickets/quick_assign";
            payload.type = "PUT";
            payload.contentType = "application/json";
            payload.data = ItilUtil.protoJSONStringify({"id":ticket_id,"assign":assign_action,"value":new_value});
            payload.beforeSend = function(jqXHR, settings){if(window.APP_ENV === "development"){
                settings.crossDomain = true;
                settings.xhrFields = { withCredentials: true }
              }
            };
        } else{
            payload.url = '/itil/'+PAGE+'/quick_assign/'+ticket_id;
            payload.type = "PATCH";
            payload.data = {assign: assign_action, value : new_value, disable_notification: ev.shiftKey, _method: 'put'};
        }
        jQuery("#all-views").data("quickAction", ticket_id);
        
        var ajaxOpts = {
            success: function (data) {
                if(data.success==true){

                jQuery('[data-ticket=' + ticket_id + '] [data-type="' + assign_action + '"] .result').text(new_text);

                //Special Processing for Priority
                if (assign_action == 'priority') {
                    jQuery('[data-ticket=' + ticket_id + '] [data-type="' + assign_action + '"] .result').append('<span class="priority-color priority-'+priority_ids[new_value]+'"></span>');
                }
                jQuery('[data-ticket=' + ticket_id + '] [data-type="' + assign_action + '"] .result').animateHighlight();

                //Special Processing for Status
                if (assign_action == 'status') {
                    if (PAGE === 'tickets') {
                        jQuery('[data-ticket=' + ticket_id + ']').removeClass('ticket-status-4').removeClass('ticket-status-5');
                        if(new_token){
                            if (new_token == "closed" || new_token == "complete") {
                                jQuery('[data-ticket=' + ticket_id + ']').addClass('module-closed');
                            }
                            else{
                                jQuery('[data-ticket=' + ticket_id + ']').removeClass('module-closed');
                            }
                        }
                        else{
                            if (new_value == 4 || new_value == 5) {
                                jQuery('[data-ticket=' + ticket_id + ']').addClass('ticket-status-' + new_value);
                            }
                        }
                    } else {
                        let statusClassPrefix = PAGE.substr(0, PAGE.length - 1);
                        let statusClass = [];
                        jQuery('[data-ticket=' + ticket_id + ']')[0].classList.forEach((className) => {
                            if(className.startsWith(statusClassPrefix + '-status-')) {
                                statusClass.push(className)
                            }
                        })
                        jQuery('[data-ticket=' + ticket_id + ']').removeClass(statusClass.join(' '))
                        jQuery('[data-ticket=' + ticket_id + ']').addClass(statusClassPrefix + '-status-' + new_value);
                    }
                    // Change possible states
                    if(typeof(PAGE)!= 'undefined' && PAGE == 'changes' && selected_item.closest('.fd-ajaxmenu').prev('li.quick-action').hasClass('change-state-menu')){
                        selected_item.closest('.fd-ajaxmenu').find('a[data-value]').hide().attr('status-item','');
                        jQuery.each(data.possible_states, function(k,v){
                            selected_item.closest('.fd-ajaxmenu').find('a[data-value="'+k+'"]').show().removeAttr('status-item');
                        });
                    }
                }

                full_menu.find('.ticksymbol').remove();
                selected_item.prepend(ticksymbol);
                selected_item.addClass('active').siblings().removeClass('active');
                full_menu.removeClass('loading');

                hideActiveMenu();
                }else{
                    full_menu.removeClass('loading');
                    hideActiveMenu();
                    jQuery('[data-ticket=' + ticket_id + '] [data-type="' + assign_action + '"] .result').animateHighlight(null,'#e04c5a',null);
                    var error_msg = I18n.t("js_translations.ticket_table_ui.failed_tickets_generic");
                    if(data.failed_flash){
                        error_msg = data.failed_flash;
                    }
                    toastr.error(error_msg,'',{extendedTimeOut:0,timeOut:0});
                    // Show warning msg for change status
                    if(typeof(PAGE)!= 'undefined' && PAGE == 'changes' && assign_action == 'status'){
                        jQuery('#trigger_status_change_warning_msg').trigger('click');
                        jQuery('#status_change_warning_msg-submit').click(function(){
                            window.location.href = '/itil/changes/'+ticket_id;
                        });
                    }
                }
                if(PAGE == "tickets" && window.ticket_view_pref=="table"){
                    jQuery("#ticket-list").find(".dataTables_scrollBody").css({overflow: "auto"});
                }
            },
            error: function(data){
              full_menu.removeClass('loading');
              hideActiveMenu();
              jQuery('[data-ticket=' + ticket_id + '] [data-type="' + assign_action + '"] .result').animateHighlight(null,'#e04c5a',null);
              var errorJson = JSON.parse(data.responseText);
              if(errorJson && errorJson.errors && errorJson.errors.first() && errorJson.errors.first().message){
                var errorMessage = errorJson.errors.first().message;
                toastr.error(errorMessage,'',{extendedTimeOut:0,timeOut:0});
              }
              if(PAGE == "tickets" && window.ticket_view_pref=="table"){
                jQuery("#ticket-list").find(".dataTables_scrollBody").css({overflow: "auto"});
              }
            }
        };
        jQuery.ajax(jQuery.extend({},payload,ajaxOpts));
        return false;
    });



bulkActionButtonsDisabled = function (module) {
    var toolbar = jQuery("#"+module+"-sub-toolbar");
    var checkedState = jQuery('#'+module+'-list .check .selector:checked').length > 0;
    if (checkedState) {
        jQuery('#'+module+'-toolbar .bulk_action_buttons .btn').removeAttr('disabled');
    } else {
        jQuery('#'+module+'-toolbar .bulk_action_buttons .btn').attr('disabled','disabled');
    }
    toolbar.find("#selected_toolbar").toggleClass("hide",!checkedState).toggleClass("visible_toolbar",checkedState);
    toolbar.find("#unselected_toolbar").toggleClass("hide",checkedState).toggleClass("visible_toolbar",!checkedState);
    toolbar.find("#select_all_txt").toggleClass("hide",checkedState)
}


ticksymbol = "<span class='icon ticksymbol'></span>";
priority_ids = {1: "low", 2:"medium", 3:"high", 4:"urgent"}

TicketListEvents = function(module) {
//MergeTicketsInitializer();
jQuery('body').append('<div id="agent_collision_container" class="hide"></div>');

// ---- EXTRACTED FROM /helpdesk/shared/_tickets.html.erb ----
    jQuery(".ticket-description-tip").livequery(function () {
        _self = jQuery(this);        
        var tipUrl = _self.data("tipUrl");
        var ticket_id = _self.parent().parent().parent().data('ticket');
        _self.qtip({
            prerender: false,
            id: ticket_id,
            position: { 
                my: 'top left',
                at: 'bottom  left',
                viewport: jQuery(window) 
            }, 
            style : {
                classes: 'ui-tooltip-ticket ui-tooltip-rounded',
                tip: {
                    mimic: 'center'
                }
            },             
            content: {
                text: TICKET_STRINGS['tooltip_loading'],
                ajax: {
                    url: tipUrl,
                    once: true
                }
            },
            show: {
                solo: true,
                delay: 500,
                effect: function(offset) {
                    jQuery(this).show("fade", 200); // "this" refers to the tooltip
                }
            },
            events: {
                show: function(event, api) {
                    working_agents = jQuery('#working_agents_' + ticket_id);
                    if (working_agents.length > 0) {
                        working_agents = working_agents.detach();
                        jQuery(api.elements.content).after(working_agents);

                        show_working_agents = false;
                        if (!working_agents.find('[rel=viewing_agents]').hasClass('hide')) {
                            jQuery(api.elements.content).parent().addClass('hasViewers');
                            show_working_agents = true;
                        } 
                        if (!working_agents.find('[rel=replying_agents]').hasClass('hide')) {
                            jQuery(api.elements.content).parent().addClass('hasReplying');
                            show_working_agents = true;
                        } 
                        if (show_working_agents) {
                            jQuery('#working_agents_' + ticket_id).show();
                        } else {
                            jQuery('#working_agents_' + ticket_id).hide();
                        }
                    }
                },
                hide: function(event, api) {
                    working_agents = jQuery(api.elements.content).parent().find('#working_agents_' + ticket_id);
                    if (working_agents.length > 0) {
                        working_agents = working_agents.detach();
                        jQuery('#agent_collision_container').append(working_agents);
                        jQuery(api.elements.content).parent().removeClass('hasViewers hasReplying');
                    }
                }
            }
        }); 
    });
    //For Agent Collision data to appear in Ticket Tooltips.
    updateWorkingAgents = function(key,type) {
        collision_dom = jQuery($(key));
        ticket_id = jQuery($(key)).data('ticket-id');
        var working_agents;
        if (jQuery('#working_agents_' + ticket_id).length == 0) {
            working_agents = jQuery('<div class="working-agents" id="working_agents_' + ticket_id + '" />');
            jQuery(working_agents).append(jQuery('<div rel="viewing_agents" class="hide symbols-ac-viewingon-listview" />'));
            jQuery(working_agents).append(jQuery('<div rel="replying_agents" class="hide symbols-ac-replyon-listview" />'));
            var container;
            if (jQuery('#ui-tooltip-' + ticket_id).length > 0) {
                container = jQuery('#ui-tooltip-' + ticket_id);
            } else {
                container = jQuery('#agent_collision_container');
            }
            container.append(working_agents);
        }

        working_agents = jQuery('#working_agents_' + ticket_id);


        if(type == "viewing") {
            viewing_agents = jQuery(working_agents).find("[rel=viewing_agents]");
            if (collision_dom.find("[rel=viewing_agents_tip]").html() != ''){
                jQuery('#ui-tooltip-' + ticket_id).addClass('hasViewers');
                viewing_agents.removeClass('hide');
                jQuery('#working_agents_' + ticket_id).show();
            } else {
                jQuery('#ui-tooltip-' + ticket_id).removeClass('hasViewers');
                viewing_agents.addClass('hide');
            }
            viewing_agents.html(collision_dom.find("[rel=viewing_agents_tip]").html());

        } else if(type == "replying") {
            replying_agents = jQuery(working_agents).find("[rel=replying_agents]");
            if (collision_dom.find("[rel=replying_agents_tip]").html() != ''){
                jQuery('#ui-tooltip-' + ticket_id).addClass('hasReplying');
                replying_agents.removeClass('hide');
                jQuery('#working_agents_' + ticket_id).show();
            } else {
                jQuery('#ui-tooltip-' + ticket_id).removeClass('hasReplying');
                replying_agents.addClass('hide');
            }
            replying_agents.html(collision_dom.find("[rel=replying_agents_tip]").html());

        }       
    }
        
     jQuery(".nav-trigger").showAsMenu();

// ---- END OF extract from /helpdesk/shared/_tickets.html.erb ----

// ---- EXTRACTED FROM /helpdesk/shared/_ticket_view.html.erb ----
  
    jQuery('#recent_ticket_count').click(function(){
        loading_box("#ticket-list");
         jQuery.ajax({
            url: "/helpdesk/tickets/custom_search",
            type: "POST",
            dataType: "script",
            data: jQuery("#FilterOptions").serializeArray(),
            success: function(msg){ 
            }
          }); 
        jQuery(this).hide();    
    }); 
    
// ---- END OF extract from /helpdesk/shared/_ticket_view.html.erb ----


        //Clicking on the row (for ticket list only), the check box is toggled.
    // jQuery('.tickets tbody tr').live('click',function(ev) {
    //  if (! jQuery(ev.target).is('input[type=checkbox]') && ! jQuery(ev.target).is('a') && ! jQuery(ev.target).is('.quick-action')) {
    //      var checkbox = jQuery(this).find('input[type=checkbox]').first();
    //      checkbox.prop('checked',!checkbox.prop('checked'));
    //      checkbox.trigger('change');
    //  }
    // });
    jQuery('#ticket-list-body .DTFC_Cloned, .tickets, .problems, .changes, .releases').find('tbody tr .check :checkbox').off('change.itil_list_checkbox');
    jQuery('#ticket-list-body .DTFC_Cloned, .tickets, .problems, .changes, .releases').find('tbody tr .check :checkbox').on('change.itil_list_checkbox', function() {
        if (jQuery(this).prop('checked')) {
          jQuery(this).parent().parent().addClass('active');
        } else {
          jQuery(this).parent().parent().removeClass('active');
        }
        var checked = jQuery(this).closest('table').find('tr .check :checkbox:checked').length;
        var totalLen = jQuery(this).closest('table').find('tr .check :checkbox').length;
        var $selectAll = jQuery("#helpdesk-select-all");
        if(checked < totalLen){
            $selectAll.prop({"checked":false,"indeterminate": checked});
        }else{
            $selectAll.prop({"indeterminate":false,"checked": checked});
        }
        bulkActionButtonsDisabled(module);
    });

    //bulkActionButtonsDisabled();
    
    //TODO. Need to remove this. Added because dynamic menus are dom manuplations instead of style.
    //jQuery('.action_assign').die();
    // Quick Actions
    

    jQuery('#leftViewMenu a[rel=default_filter]').click(function(ev) {
        setCookie('wf_order','created_at');
        setCookie('wf_order_type','desc');
    });
    jQuery('#leftViewMenu a').click(function(ev) {
        filter_opts_sisyphus.manuallyReleaseData();
    });

    jQuery(document).on("click", '#export_tickets,#request_item_btn,.action_assign,.next_page,.prev_page,a[rel="next"]', function() {
        jQuery(".no_fade_notice").fadeOut('slow',function(){
            jQuery(this).remove();
        });
    });

    jQuery(".helpdesk_ticket_left, .helpdesk_ticket_right").ajaxSuccess(function(event, xhr, settings) {
      if((settings.url == "/helpdesk/tickets/custom_search") || (settings.url.indexOf('/helpdesk/tickets/filter_options') != -1)){
        jQuery(".no_fade_notice").fadeOut('slow',function(){
            jQuery(this).remove();
        });
      }
    });
    
/*if (getCookie('ticket_list_updated') == "true") {
    if (supports_html5_storage()) {
        
        eval(window.localStorage['updated_ticket_list']);
        if (window.localStorage['is_unsaved_view']) {
            jQuery("#active_filter").addClass('unsaved').text(TICKET_STRINGS['unsaved_view']);
        }
        setCookie('ticket_list_updated',true);
    }
}*/

    jQuery("#"+module+"-sub-toolbar").off("click","#helpdesk-select-all").on("click","#helpdesk-select-all", function(ev){
        var checkState = jQuery(this).prop("checked");
        jQuery(this).toggleClass("checked");
        checkState =  jQuery(this).hasClass("checked");
        jQuery(this).prop("checked", checkState);
        var $leftFrozenChecks = jQuery("#tickets-expanded #table-list-view .DTFC_LeftWrapper input[type=checkbox].selector");
        var $checkboxes = $leftFrozenChecks.length > 0 ? $leftFrozenChecks : jQuery("#tickets-expanded input[type=checkbox].selector"); //checks all the checkboxes in frozen column, otherwise selects all checkboxes (for card view and table view without frozen columns)
        $checkboxes.prop("checked", checkState).trigger('change');
    }); 

    jQuery("#tickets-expanded").on("click",".ticket_subject,.td-ticket-status, td.text_right", function(evt){
        var ticket_subject = jQuery(this).closest("tr").find(".subject_link");
        var _target = jQuery(evt.target);
        if(ticket_subject.length && !(_target.hasClass("user_name") || _target.hasClass("subject_link") || _target.hasClass("known_error") || _target.hasClass("subject_style"))){
            if(evt.ctrlKey || evt.metaKey){
                window.open(jQuery(this).closest("tr").find(".ticket_subject a").attr("href"), "_blank");
            }else{
                ticket_subject[0].click();
            }
        }
    })
}
