
bulkActionButtonsDisabled = function () {
	var toolbar = jQuery("#ticket-sub-toolbar");
	var checkedState = jQuery('#ticket-list .check .selector:checked').length > 0;
	if (checkedState) {
		jQuery('#ticket-toolbar .bulk_action_buttons .btn').removeAttr('disabled');
	} else {
		jQuery('#ticket-toolbar .bulk_action_buttons .btn').attr('disabled','disabled');
	}
	toolbar.find("#selected_toolbar").toggleClass("hide",!checkedState).toggleClass("visible_toolbar",checkedState);
	toolbar.find("#unselected_toolbar").toggleClass("hide",checkedState).toggleClass("visible_toolbar",!checkedState);
	toolbar.find("#select_all_txt").toggleClass("hide",checkedState);
}
ticksymbol = "<span class='icon ticksymbol'></span>";
priority_ids = {1: "low", 2:"medium", 3:"high", 4:"urgent"}

TicketListEvents = function() {

	Fjax.beforeNextPage = function() {
		jQuery('#ticket_pagination').html('<span class="disabled prev_page"><span class="ficon-chevron-previous"></span></span><span class="disabled next_page"><span></span></span>');
		// Disabling Prev/Next pagination buttons when switching views or going to next page.
	}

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
	    jQuery("#ticket-list").html("<div class='sloading loading-small loading-block'></div>"); 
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
	// 	if (! jQuery(ev.target).is('input[type=checkbox]') && ! jQuery(ev.target).is('a') && ! jQuery(ev.target).is('.quick-action')) {
	// 		var checkbox = jQuery(this).find('input[type=checkbox]').first();
	// 		checkbox.prop('checked',!checkbox.prop('checked'));
	// 		checkbox.trigger('change');
	// 	}
	// });

	jQuery('.tickets tbody tr .check :checkbox').die();
    jQuery('.tickets tbody tr .check :checkbox').live('change', function() {
        if (jQuery(this).prop('checked')) {
          jQuery(this).parent().parent().addClass('active');
        } else {
          jQuery(this).parent().parent().removeClass('active');
        }
		var checked = jQuery('.tickets tbody tr .check :checkbox:checked').length;
		var totalLen = jQuery('.tickets tbody tr .check :checkbox').length;
		var $selectAll = jQuery("#helpdesk-select-all");
		if(checked<totalLen){
			$selectAll.prop({"checked": false,"indeterminate": checked});
		}else{
			$selectAll.prop({"indeterminate": false,"checked": checked});
		}
        bulkActionButtonsDisabled();
    });

	//bulkActionButtonsDisabled();
	
	jQuery('#leftViewMenu a[rel=default_filter]').click(function(ev) {
		setCookie('wf_order','created_at');
		setCookie('wf_order_type','desc');
	});

	// Uncheck select all checkbox before navigate to next & prev page (in pagination)
	jQuery('body').on('click.ticket_list', '.next_page, .prev_page', function () {
		jQuery('#helpdesk-select-all').prop('indeterminate',false);
	});
}

/**
 * Ticket Table View
 * Extending the TableView Class to implement customizations on the table required for Ticket List Page
 */
window.TicketTableView = function(options){
	module_name = options.module_name
	module_str = module_name.substr(0, module_name.length - 1) 
	//Fetch Data from v2 API
	function fetchDetails(payload, fetchHeaders){
		this.tableView.loader(true);
		jQuery("#table_view_nodata").addClass("hide");
		payload = payload || {};
		var ajaxOpts = {};
			ajaxOpts.url = API_V2_PATH + "/" + module_name + "/filtered_index";
			payload.list_headers = fetchHeaders;
			if(fetchHeaders && window.ticket_table_view_const.cached_filters){
				payload.cached_filters = window.ticket_table_view_const.cached_filters;
			}
			if(!fetchHeaders && this.updated_at){
				payload.updated_at = this.updated_at;
			}
			if(module_name == 'changes' && window.ticket_table_view_const.index_filters && window.ticket_table_view_const.index_filters.value) {
				payload.value = window.ticket_table_view_const.index_filters.value;
			}
			ajaxOpts.data = ItilUtil.protoJSONStringify(payload);
			ajaxOpts.contentType ="application/json";
            ajaxOpts.type = "POST";
            ajaxOpts.success =  jQuery.proxy(function(response){
                if(response.data){
					var dataArray = [];
					for(var i=0; i<response.data.length; i++){
						var rowData = response.data[i];
						rowData.assigned_to = "";
						rowData.check = "";
						dataArray.push(rowData);
					}
					this.tableView.setData(dataArray);
				}
				if(response.headers){
					this.tableView.setColumns(response.headers);
					fetchHeaders = true;
				}
				if(response.updated_at){
					this.updated_at = response.updated_at;
				}
				updateHeader(response);

				if(response.failed_item_hash){
					var failed_item_template = HBSUtils.getTemplate('tickets/failed_tickets_list')({failed_item_arr: response.failed_item_hash, url: response.cname === "ticket" ? "/helpdesk/tickets" : "/itil/"+response.cname+"s"});
					var element = jQuery("#failed_tickets-content").length ? jQuery("#failed_tickets-content") : jQuery("#failed_tickets");
					element.html(failed_item_template);
				}
			},this);
			ajaxOpts.error = jQuery.proxy(function(e){
				if(e.status==401 || e.status==403){
					window.location.href = "/support/login";
				}else{
					if(!this.tableView.data.length){
						this.tableView.setData([]);
					}
					toastr.error(I18n.t("js_translations.ticket_table_ui.table_error_msg"));
				}
			},this);
			ajaxOpts.complete = jQuery.proxy(function(xhr){
				var responseData = {};
				try{
					responseData = JSON.parse(xhr.responseText);
				}catch(e){}
				if((!this.tableView.data.length && !responseData.data) ||  (responseData.data && !responseData.data.length)){
					if (module_name == 'tickets') {
						var view_name = window.ticket_table_view_const.view_name && !jQuery('.view_filters').hasClass("disable-hover") ? window.ticket_table_view_const.view_name : I18n.t("js_translations.ticket_table_ui.this_view");
						var template = HBSUtils.getTemplate('tickets/ticket_table_view_noinfo')({view_name: view_name, current_filter: window.ticket_table_view_const.current_filter});
						var no_data_container = jQuery("#table_view_nodata").length? jQuery("#table_view_nodata"):jQuery("#ticket-list");
					}
					else{
						var view_name = window.ticket_table_view_const.view_name && !jQuery('.view_filters').hasClass("disable-hover") ? window.ticket_table_view_const.view_name : I18n.t("js_translations.ticket_table_ui.this_view");
	                    view1 = I18n.t("js_translations.itil_table_ui."+module_name)
	                    view2 = I18n.t("js_translations.modules."+module_name)
	                    var template = HBSUtils.getTemplate('tickets/itil_table_view_noinfo')({view_name: view_name, current_filter: window.ticket_table_view_const.current_filter, module_type: module_name, view1: view1, view2: view2});
	                    var no_data_container = jQuery("#table_view_nodata").length? jQuery("#table_view_nodata") : jQuery("#" + module_str + "-list");
					}

					no_data_container.html(template).removeClass("hide");
					jQuery("#table_view_loader, #table-list-view, #ticket-sub-toolbar,"+"#" + module_str + "-sub-toolbar" ).addClass("hide");
					jQuery("#initial_loader").remove();
					return false;
				}
				if(fetchHeaders){
					this.tableView.renderTableView();
				}else{
					this.tableView.loader(false);
					this.tableView.updateDataTable();
				}
			},this);
            ajaxOpts.beforeSend = function(jqXHR, settings){
                if(window.APP_ENV === "development"){
                  settings.crossDomain = true;
                  settings.xhrFields = { withCredentials: true }
                }
            };
        jQuery.ajax(ajaxOpts);
	}

	//Update Sorting/Pagination Data in Ticket Header
	function updateHeader(response){
		var offset = response.offset;
		var length = response.data.length;
		jQuery("#ticket_list_start").text(offset+1);
		jQuery("#ticket_list_end").text(offset+length);
		var sort_order = jQuery("#FilterOptions").find("[name='wf_order']").val();
		var sort_order_text = jQuery("#SortMenu").find("[wf_order="+sort_order+"]").text().trim();
		jQuery("#ticket_sort_index b").text(sort_order_text);
		jQuery('#ticket_pagination').html('<span class="disabled prev_page"><span class="ficon-chevron-previous"></span></span><span class="disabled next_page"><span class="ficon-chevron-next"></span></span>');

	}

	//Customized Formats to define how the data has to be rendered in specific column
	function getColumnFormats(){
		var columnFormats = {
			"requester": function(aaData, name){
				var requesterString = "<a class='user_name ellipsis' ";
				if(window.ticket_table_view_const.view_contact_priv){
					requesterString += "rel='contact-hover' data-contact-id='{0}' data-contact-url='{1}' ";
				}
				requesterString += "target='_blank' href='/users/{2}' data-original-title=''>{3}";
				if (aaData.aData.vip_user) {
					requesterString += "  <i class='vip-crown ficon-crown'></i>";
				}
				requesterString += "</a>";
				return ItilUtil.format(requesterString,[aaData.aData.requester_id,aaData.aData.hover_url,aaData.aData.requester_id,escapeHtml(name)]);
			},
			"ticket_subject": function(aaData, name){
				 if (module_name == "tickets") {
                  	var subject = "<i class='auto_refresh_cont'></i><h3 class='ticket-description-tip' data-tip-url='{0}'>" +
					"<a class='ticket_subject_link subject_link' data-pjax='#body-container' href='/helpdesk/tickets/{1}'>{2}</a>" +
					"<a class='ticket_id_link' data-pjax='#body-container' href='/helpdesk/tickets/{3}'><span class='ticket_id'>#{4}</span></a>"+
					"</h3>";
                } else {
                	var subject = "<i class='auto_refresh_cont'></i> <h3 class='ss' data-tip-url='{0}'>" +
                    "<a class='ticket_subject_link subject_link' href='/itil/" + module_name + "/{1}'>{2}</a>" +
                    "<a class='ticket_id_link' href='/itil/" + module_name + "/{3}'><span class='ticket_id'>#{4}</span></a>" +
                    "</h3>";
                }
				return ItilUtil.format(subject,[aaData.aData.note_url, aaData.aData.display_id, escapeHtml(name), aaData.aData.display_id, aaData.aData.human_display_id]);
			},
			"priority": function(aaData, name) {
				var priority_url =  API_V2_PATH + "/" + module_name + "/fetch_drop_down_values?assign=priority"
				return "<span class='" + (aaData.aData.is_editable ? "quick-action dynamic-menu" : "") + "' data-static-menu='true' data-menuid='tkt_priority' data-options-url= " + priority_url + " data-object='ticket' data-object-id='" + aaData.aData.display_id + "' data-type='priority'><span class='result ellipsis drop-right'><span class='priority-color priority-" + aaData.aData.priority_key + "'></span>" + name + "</span></span>";
			},
			"state": function(aaData, name){
				var state =  "<span class='"+name+" subject_style";
				if(name == "customer_responded_overdue"){
					styleClass = "customer_responded_overdue_hover"
					style_tooltip = I18n.t("js_translations.ticket_table_ui.friendly_status.overdue");
					state +=" tooltip' data-original-title = '"+style_tooltip+"'><span class= '"+styleClass+"' ></span>" 
				}else{
					state += "'><span class= '' ></span>";
				}
				if(name){
					state += I18n.t("js_translations.ticket_table_ui.friendly_status."+name);
				}
				state += "</span>";
				return state;
			},
            "status": function(aaData, name) {
                if (module_name == "changes") {
                    var status_url = API_V2_PATH + "/" + module_name + "/" + aaData.aData.display_id + "/fetch_change_status_values"
                } else {
                    status_url = API_V2_PATH + "/" + module_name + "/fetch_drop_down_values?assign=status"
                }
                return "<span class='" + (aaData.aData.is_editable ? "quick-action dynamic-menu" : "") + "'  data-change-statuses='true' data-options-fetched='true' data-static-menu='true' data-menuid='tkt_status' data-options-url= " + status_url + "  data-object='ticket' data-object-id='" + aaData.aData.display_id + "' data-type='status'><span class='result ellipsis drop-right'>" + name + "</span></span>";
            },
			"assigned_to": function(aaData, name){
				var rowData = aaData.aData;
				if(rowData.agent) rowData.agent = rowData.agent.replace(/'/g, '&apos;');
				var workspaceId = (rowData.workspace && rowData.workspace.id)  ? (" data-workspace-id='"+rowData.workspace.id+"'") : '';
				var assignedTo = "<span class='group-agent-parent "+(aaData.aData.is_editable ? "editable" : "")+"' data-object='ticket' data-object-id='"+rowData.display_id+"' "+workspaceId+"><span class='result group-agent drop-right "+ (aaData.aData.is_editable ? "editable" : "read_only")+"' data-group-id='"+(rowData.group_id||"")+"' data-group-name='"+(rowData.group||"")+"' data-agent-id='"+(rowData.agent_id||"")+"' data-agent-name='"+(rowData.agent||"")+"'></span></span>";
				return assignedTo;
			},
			"created_at_date":dateFormat,
			"updated_at_date":dateFormat,
			"due_date": dateFormat,
			"planned_start_date": dateFormat,
            "planned_end_date": dateFormat,
            "closed_at_date": dateFormat,
			"workspace": function(aaData, name){
				var data = jQuery.extend(aaData.aData.workspace, {logo_cls: 'small-drop'});
				return HBSUtils.getPartials("workspace")["_logo"](data);
			}
		};
		return columnFormats;
	}
	function dateFormat(aaData, date){
		var renderer = date ? ItilUtil.getDateTime(date, "filter_format", true, true) : "-";
		return "<span>"+renderer+"</span>";
	}
	function toggleScroll(enable){
		var state = enable ? "auto":"hidden"; 
		jQuery("#" + module_str + "-list").find(".dataTables_scrollBody").css({overflow: state});
	}

	function init(addFilters, payload){
		this.cachedPayload = null;
		jQuery("#ticket-toolbar-bottom").empty();
		if(payload && ticketTableView.getInitedState()){
			this.cachedPayload = payload;
			this.fetchDetails(payload, true);
			return false;
		}
		var emptyTableText = "<span class='empty_text'>"+I18n.t("js_translations.ticket_table_ui.no_ticket_view")+"<br/>";
		var all_tickets_link = '<a data-pjax="#body-container" data-parallel-url="/helpdesk/tickets/filter_options?filter_name=all_tickets" data-parallel-placeholder="#ticket-leftFilter" href="/helpdesk/tickets/filter/all_tickets">'+I18n.t("js_translations.ticket_table_ui.all_tickets")+'</a>';
		if(window.ticket_table_view_const.current_filter == "new_and_my_open"){
			emptyTableText+= "<span class='single_link'>"+I18n.t("js_translations.ticket_table_ui.no_tickets_subtext_single",{view_1: all_tickets_link})+"</span>";
		}else{
			var new_open_tickets_link = '<a data-pjax="#body-container" data-parallel-url="/helpdesk/tickets/filter_options?filter_name=new_and_my_open" data-parallel-placeholder="#ticket-leftFilter" href="/helpdesk/tickets/filter/new_and_my_open">'+I18n.t("js_translations.ticket_table_ui.new_and_my_open")+'</a>';
			emptyTableText+= I18n.t("js_translations.ticket_table_ui.no_tickets_subtext",{view_1: new_open_tickets_link, view_2: all_tickets_link});
		}
		emptyTableText+= '</span>'
		var table_view_configs = {    
			containerSelector: "#" + module_str + "-list",
			module: module_name,
			checkBoxEnabled: true,
			checkboxAttribute: "name='ids[]' id='ids_'",
			columnsCustomizable: true,
			defaultColWidth: "120px",
			emptyTableText: emptyTableText,
			sortableTable: false,
			colStorageObjName: module_str+"_table_"+window.account_attributes.account_id+"_"+window.current_user_id,
			selectedWorkspace: window.ticket_table_view_const.index_filters.workspace_id,
			customColWidths: {
				"requester": "150px",
				"ticket_subject":"380px",
				"check": "25px",
				"assigned_to":"200px",
				"sla_status": "150px",
				"source": "120px",
				"created_at_date": "160px"
			},
			groupedColumns: {
				"ticket_subject": "ticket_subject",
				"display_id": "ticket_subject",
				"agent": "assigned_to",
				"group": "assigned_to"
			},
			drawCallback: jQuery.proxy(function(){
				var page =  window.ticket_table_view_const.index_filters.page || jQuery("#FilterOptions").find("[name='page']").val();
				if (module_name == "tickets"){
					jQuery.getScript('/helpdesk/tickets/full_paginate?total_entries=0&page='+page);
				}
				else{
					jQuery.getScript('/itil/' + module_name + '/full_paginate?total_entries=0&page='+page);
				}
				jQuery("#" + module_str + "-sub-toolbar").toggleClass("hide",!this.tableView.hasData());
				jQuery("#helpdesk-select-all").prop("checked",false).prop("indeterminate", false);
				bulkActionButtonsDisabled("ticket");
				jQuery("#index_refresh_alert").hide();
				jQuery(".quick-action").on("click", function(e){
					toggleScroll(false);
				});
				if(window.shortcuts || window.shortcuts != null){
					shortcuts.setListItemCursor('#table-list-view .dataTables_scrollBody tbody tr');
				}
				set_sidebar_height();
				window.FW_RUM_SSR_ADAPTER.resolveHeroRendered();
			},this),
			rowCallback: function(row,data){
				let statusClassPrefix = module_str || 'ticket';
				jQuery(row).addClass("ticket-row " + statusClassPrefix + "-status-" +data.status_id).attr("data-ticket",data.display_id);
			},

			columnDataFormat: getColumnFormats(),
			colUpdateAPI: API_V2_PATH + "/" + module_str + "_personalised_columns_views/save",
			colUpdateCallback: jQuery.proxy(function(columns){
				//jQuery("#FilterOptions").trigger("change");
				var payload = this.cachedPayload;
				delete payload.filter_name;
				jQuery("#ticket-toolbar-bottom").empty();
				this.fetchDetails(payload, true);
				window.ticket_table_view_const.selectedColFields = Object.keys(columns);
			},this)
		};
		this.tableView = new TableView(table_view_configs);
		var initialPayload = {};
		if(addFilters){
			initialPayload = jQuery("#FilterOptions").serializeObject();
			delete initialPayload.filter_name;
		}
		// _.each(["requester_id","tag_id","report_type","type"], function(prop){
		_.each(["report_type","type","page"], function(prop){
			initialPayload[prop] = window.ticket_table_view_const.index_filters[prop];
		});

		initialPayload["bulk_failed_items_hash"] = window.ticket_table_view_const.bulk_failed_items_hash;
		initialPayload["delete_failed_items"] = window.ticket_table_view_const.delete_failed_items;
		initialPayload['workspace_id'] = table_view_configs.selectedWorkspace;
		initialPayload['workspace_changed'] = 'true';
		this.cachedPayload = initialPayload;
		this.fetchDetails(initialPayload, true);
		
		jQuery("#sliding,#page-slider").click(function(){
			setTimeout(function(){jQuery('#table-list-view').resize()},200);
		});
		this.inited = true;
		jQuery(document).on("click.ticketdet", function(e){
			toggleScroll(true);
		});
		jQuery(document).on("pjax:start.ticketdet", jQuery.proxy(function(e) {
		  this.destroy();
		  jQuery(document).off(".ticketdet");
		},this));
	}

	function destroy(){
		if(this.tableView) this.tableView.unbindEvents();
		this.tableView = null;
		this.inited = false;
		jQuery("#ticket-toolbar-bottom").empty();
	}

	function getInitedState(){
		return this.inited;
	}

	return {
		init: init,
		fetchDetails: fetchDetails,
		destroy: destroy,
		getInitedState: getInitedState
	}
}

function ticketListScCallback(ele, toggle){
	if(ticketTableView.tableView){
		ticketTableView.tableView.toggleTableClass(ele, "sc-item-selected" ,toggle);
	}
}
