var state_flow_data = '', status_data = '', save_draft_json, stateChangeMap = {}, published_data, __operation = '', fieldInfo,
changeLifecycleMethods = (function(){
	var methods = {};

	methods.ids_list = function(){
		return {
			"triggerDeleteStatus" : "#trigger_delete_status",
			"triggerAddTransition" : "#trigger_add_transition",
			"triggerDeleteTransition" : "#trigger_delete_transition",

			"deleteStatusModal" : "#delete_status_modal",

			"deleteTransitionModal" : "#delete_transition_modal",

			"selectStatus" : "#select-status",

			"cb_itil_task" : "#cb_itil_task",
			"cb_approval_status" : "#cb_approval_status",

			"transitionModal" : "#transition_modal",

			"modalOverlay" : ".modal-overlay",

			"reorderStatuses" : "#reorder_statuses",
			"lockModel": "#lock_modal"
		}
	};

	methods.renderTemplate = function(url, id, path, change_type, get_statuses){
		// Render EJS templates
		privateApiAjax({
			url: url,
			dataType: "json",
			success: function(data){
				state_flow_data = data;
				if(get_statuses){ // Get status names
					privateApiAjax({
						url: changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.STATUS_LIST_API_URL, {}),
						dataType: "json",
						success: function(res){
							status_data = res.status;
							jQuery(id).html(JST[path]({data: data, get_status_name: status_data}));

							// Genereate arrow lines
							jQuery('#change-rule-items > .change-rule-item').each(function(){
								changeLifecycleMethods.generateArrows(this);
							});
                        	if(data.state_flow.status != CHANGE_LIFECYCLE_CONSTANTS.TYPE_NA) {
                                jQuery("#edit_link").removeClass("hide");
                                jQuery("#hide_primary_btns").removeClass("hide");
                            } else {
                                jQuery(".type-info").removeClass("hide");
                            }
							changeLifecycleMethods.populateNewStatusItems();
							changeLifecycleMethods.updateCreationState();
						}
					});

					if(change_type){ // Update change type in header
						jQuery(change_type).text(data.state_flow.name)
						jQuery(".change-lifecycle-container .title").text(data.state_flow.name);
					}

					save_draft_json = { // Data for update and creat draft operations
						"state_flow" : {
							"transitions": {
								"added": {},
								"removed": []
							},
							"name": data.state_flow.name,
							"description": data.state_flow.description,
							"state_list": data.state_flow.state_list,
							"parent_id": state_flow_data.state_flow.parent_id || state_flow_data.state_flow.id,
							"condition_data": state_flow_data.state_flow.condition_data,
                            "state_properties": state_flow_data.state_flow.state_properties || {}
						}
					};
				}
				else{ // Listview
					jQuery(id).html(JST[path]({data: data}));
				}
			}
		});
	};

	methods.setEditPageURL = function(id, elm){
		privateApiAjax({
			url: changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.LIST_VIEW_API_URL, {}),
			dataType: "json",
			success: function(res){
				jQuery.each(res.state_flows,function(){
				  	if(this.status == parseInt(CHANGE_LIFECYCLE_CONSTANTS.DRAFT_STATE) && id == this.parent_id){
				  		jQuery(elm).attr('href', changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.EDIT_STATE_FLOW_URL, {"{id}": this.id}));
				  	}
				});
			}
		});
	};

	methods.sortTransitions = function(el){
	    var tr_list = jQuery(el),
	      	tr_item = tr_list.children('.option'),
	      	state_order = save_draft_json.state_flow.state_list;

	    jQuery.each(state_order,function(){
	    	var item = this;
	      	jQuery.each(tr_item,function(){
		      	if(item == parseInt(jQuery(this).attr('data-id')))
					tr_list.append(jQuery(this));
		    });
		});
	};

	methods.updateTransitionData = function(val, cb_task, cb_approval, row_id, mandatory_fields){
		var option_data = { "to_state" : parseInt(val), "entry_criteria" : [] }, fields = {};

		if(save_draft_json.state_flow.transitions.added[row_id] == undefined)
			save_draft_json.state_flow.transitions.added[row_id] = [];
		
		changeLifecycleMethods.removeTransitionObject(val, row_id);

		if(cb_task)
			option_data.entry_criteria.push({"name": "itil_tasks::status", "value": 3, "operator": "is"});
		if(cb_approval)
			option_data.entry_criteria.push({"name": "approval_status", "value": approval_status_approved, "operator": "is"});

		if(mandatory_fields[0] != undefined){ // planning_fields
			jQuery.each(mandatory_fields[0], function(){
				option_data.entry_criteria.push({"name": this.name, "value": "", "operator": "is_not"})
			});
		}
		if(mandatory_fields[1] != undefined){ // custom_fields
			jQuery.each(mandatory_fields[1], function(){
				if(!this.required){ // Check for "required" form fields
					fields[this.id] = {"name": this.name, "value": "", "operator": "is_not"};
					if(this.custom_field){
						fields[this.id].custom_field = true
						if(this.operator == "selected"){
							fields[this.id].operator = "selected";
							fields[this.id].type = "boolean";
						}
					}
				}
			});
		}
		option_data.entry_criteria.push({ "fields" : fields }); // to avoid entry_criteria empty array.
		
		save_draft_json.state_flow.transitions.added[row_id].push(option_data);
	};

	methods.removeTransitionObject = function(val, row_id){ // Remove objects if added { }
		if(save_draft_json.state_flow.transitions.added[row_id] != undefined){
			jQuery.each(save_draft_json.state_flow.transitions.added[row_id], function(k, v){
				if(v != undefined && v.to_state == parseInt(val))
					save_draft_json.state_flow.transitions.added[row_id].splice(k,1);
			});
		}
	};

	methods.removeTransitionData = function(val, row_id, id){ // Send removed[] transitions 
		save_draft_json.state_flow.transitions.removed.push(parseInt(id))
		changeLifecycleMethods.removeTransitionObject(val, row_id);
	};

	methods.deleteTransitionPill = function(elm){
		jQuery('.change-rule-item[data-id="'+elm.attr('data-id')+'"] .option[data-id="'+elm.attr('data-option-id')+'"]').remove();
		changeLifecycleMethods.sortTransitions('.change-rule-item[data-id="'+elm.attr('data-id')+'"] .change-rule');

		changeLifecycleMethods.removeTransitionData(elm.attr('data-option-id'), elm.attr('data-id'), elm.attr('data-elm-id'));
		changeLifecycleMethods.generateArrows('.change-rule-item[data-id="'+elm.attr('data-id')+'"] .change-rule');
	};

	methods.setAttrForDelete = function(el, obj){
		jQuery(el).attr({
			'data-id': obj.closest('.change-rule-item').attr('data-id'), 
			'data-option-id': obj.closest('.option').attr('data-id'),
			'data-elm-id': obj.closest('.option').attr('id')
		});
	};

	methods.generateArrows = function(list){ // L shaped arrows
		var list = jQuery(list),
			options = list.find('.option'),
			l = options.length,
			dir = jQuery("html").attr("dir") == "rtl",
			dir_name = dir ? 'right' : 'left',
			dir_margin = dir ? 'margin-right' : 'margin-left';

		jQuery.each(options, function(index){
			var i = parseInt(index) + 1;
			jQuery(this).find('.arrow-V').height(30*i).css(dir_name, l*32 - 30*i).end()
						.find('.arrow-H').width(30*i).css(dir_margin, l*32 - 30*i);
		});
	};

	methods.populateNewStatusItems = function(){
		var li = '', text = [];
		jQuery('#change-rule-items .change-rule-head > h3').each(function(){ // Get all added status names
			text.push(jQuery(this).text());
		});

		jQuery.each(status_data, function(k, v){ // Check status names which are not added
			if(text.indexOf(v) == -1)
				li = li + '<li><a href="#" data-id="'+k+'">'+v+'</a></li>';
		});
		jQuery('#add-new-status .dropdown-menu').html((li != '') ? li : '<li class="muted">'+I18n.t("js_translations.change_lifecycle.no_status")+'</li>');
	};

	methods.publishDraft = function(publishUrl, type) {
		data = save_draft_json;
		data["status_map"] = stateChangeMap;
		data["token"] = state_flow_data.state_flow.updated_at_token;
		json_data = JSON.stringify(data);
		
		privateApiAjax({
	      url: publishUrl,
	      dataType: "json",
	      type: type,
	      contentType: 'application/json',
	      data: json_data,
	      success: function(data){
	      	changeLifecycleMethods.loadShowPage(data, 'published');
	      },
	      statusCode: {
	      	403: function(response) {
	      		var resp = JSON.parse(response.responseText);
	      		if(resp.code == "item_not_in_sync") {
	      			jQuery('#trigger_out_of_sync').trigger('click');
                    jQuery('#out_of_sync-submit').attr({ 'url': publishUrl, 'type': type });
                    __operation = 'publish_draft';
	      		}  else if (resp.code == "lifecycle_already_published" || resp.code == "action_restricted") {
                    jQuery('#trigger_publish_draft_error').trigger('click');
                    jQuery('#publish_draft_error-submit').attr('href', changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.LIFECYCLE_LIST_URL, {})).removeAttr("data-submit");
                    jQuery('#publish_draft_error-cancel').hide();
                }
	      	}
	      },
	      complete: function(data) {
	      	jQuery(".save_drop_down").hide();
	        jQuery(".save-dropdown").toggleClass("open");
	      }
 	 	});
	};

	methods.generateUrl = function(url, params){
		if (url.includes('/admin/change_management')){
			url = url.replace('/admin/change_management', '/ws/'+current_ws_id+'/admin/change_management');
		}else if(url.includes('/change_management')){
			url = url.replace('/change_management', '/ws/'+current_ws_id+'/change_management');
		}
		jQuery.each(params, function(key, value){
			url = url.replace(key, value)
		});
		return url;
	};

	methods.loadShowPage = function(res, type){
      	var id = res.state_flow.id
      	var show_api_url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.SHOW_STATE_FLOW_API_URL, {"{id}": id});
      	var show_url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.SHOW_STATE_FLOW_URL, {"{id}": id});
      	var edit_url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.EDIT_STATE_FLOW_URL, {"{id}": id});

      	jQuery("#publish_draft").modal('hide');
      	jQuery('#change-lifecycle-details').html('<div class="fs-animation"></div>');
      	history.pushState("", "", show_url);
        jQuery('.edit-page').off("click",".change-rule-head .ficon-lock-fields");
      	jQuery('.edit-page').removeClass('edit-page');
      	jQuery('body').addClass('change-lifecycle-show-page').find('input[type="checkbox"]').prop('disabled',true);
      	jQuery('#apply_reorder_btns').remove();
      	jQuery('.label-draft').remove();
      	changeLifecycleMethods.renderTemplate(show_api_url, '#change-lifecycle-details', CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.SHOW, '#change_type', true);
      	jQuery('#hide_primary_btns').html('<a href='+edit_url+' class="btn btn-primary mt4">'+I18n.t("js_translations.edit")+'</a>');
		toastr.success(I18n.t("js_translations.change_lifecycle."+type));
      	jQuery('#transition_modal').addClass('readonly');
	};

	methods.triggerPublish = function() {
		var url = '', type = '', empty_status_list = changeLifecycleMethods.hasUnusedStatusRows();

		if(state_flow_data.state_flow.status == CHANGE_LIFECYCLE_CONSTANTS.DRAFT_STATE){
			var id = state_flow_data.state_flow.id;
			url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.PUBLISH_DRAFT_URL,{"{id}": id}), type = 'PUT';
		} else {
			url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.CREATE_PUBLISH_DRAFT_URL, {}), type = 'POST';
            save_draft_json.state_flow.parent_id = state_flow_data.state_flow.id;
			changeLifecycleMethods.collectTransitionData();
		}
		
		if(!empty_status_list){
			var rule_items = jQuery('#change-rule-items > .change-rule-item'), chevron_items = [];
			
			jQuery(rule_items).each(function(){ // Get all status names
				chevron_items.push(jQuery(this).find('> .change-rule-head > h3').text());
			});

			jQuery("#publish_chevron_modal").html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.CHEVRON_VIEW]({ items: chevron_items, change_type: state_flow_data.state_flow.name}));
	        jQuery("#trigger_publish_chevron").trigger("click");
	        changeLifecycleMethods.initChevron();
	        jQuery('#publish_chevron_modal-submit').attr({ 'url': url, 'type': type });
		}
	};

	methods.updateCreationState = function(){
		var rule_items = jQuery('#change-rule-items > .change-rule-item');
		jQuery('#creation_state').text(rule_items.first().find('> .change-rule-head > h3').text());
		// Hide delete icon when only one row is there
		if(rule_items.length == 1)
			rule_items.first().find('.ficon-delete').hide();
		else
			rule_items.first().find('.ficon-delete').removeAttr('style');
	};

	methods.collectTransitionData = function() {
		save_draft_json.state_flow.transitions.added = {};
		save_draft_json.state_flow.transitions.removed = [];
		jQuery('#change-rule-items .change-rule-item').each(function(){
			var row_id = parseInt(jQuery(this).attr('data-id'));
			jQuery(this).find('.option[data-id]').each(function(){
				var elm = jQuery(this);
				
				if(!elm.data('planning_fields') || !elm.data('custom_fields'))
					changeLifecycleMethods.attachFieldsJSONData(elm.attr('id'), elm.closest('.change-rule-item').attr('data-id'));

				changeLifecycleMethods.updateTransitionData(parseInt(elm.attr('data-id')), elm.attr('data-task') == "true", elm.attr('data-approval-status') == "true", row_id, [elm.data('planning_fields'), elm.data('custom_fields')]);
			});
		});
	}

	methods.attachFieldsJSONData = function(opt_id, row_id){ // Set data() from JSON
		var fields_obj = changeLifecycleMethods.fieldsObj(opt_id, row_id);

		if (fields_obj[0].entry_criteria && fields_obj[0].entry_criteria.length) { // shouldn't proceed if entry_criteria is an empty array. it will create issues in filteredFields method (we have more account's data in the production with empty array)
			var filteredFields = changeLifecycleMethods.filteredFields(fields_obj[0]),

			fields = filteredFields[0].concat(filteredFields[1]), list = jQuery('#edit_fields_list'),
			li_fields = [];
			
			jQuery.each(fields, function(){
				list.find('li input[name="'+this.name+'"]').prop('checked', true);
			});
			li_fields = changeLifecycleMethods.getCheckedFieldsData(true);
			list.find('input:not([disabled])').prop('checked', false);

			jQuery('#change-rule-items .option[id="'+opt_id+'"]').data({ 'planning_fields': li_fields[0], 'custom_fields': li_fields[1] });
		}
	};

	methods.fieldsObj = function(opt_id, row_id){ // Get state transition row data
		var obj = state_flow_data.state_flow.transitions[row_id];

		if(jQuery('#published_details_modal').hasClass('in'))
			obj = published_data.state_flow.transitions[row_id];

		return _.filter(obj, function(k,v){
			return k.id == parseInt(opt_id)
		});
	};

	methods.filteredFields = function(fields_obj){ // Get fields data from a state
		var len = fields_obj.entry_criteria.length - 1,
			
		planning_fields = _.filter(fields_obj.entry_criteria, function(k,v){
			return k.operator == "is_not"
		}),

		custom_fields = _.filter(fields_obj.entry_criteria[len].fields, function(k,v){
			return k
		});

		return [planning_fields || [], custom_fields || []];
	};

	methods.getCheckedFieldsData = function(excludeFormFields){
		var li_planning = [], li_custom = [];
		jQuery('#edit_fields_list .planning_fields input:checked').each(function(){
			li_planning.push({name:jQuery(this).attr('name'), label:jQuery(this).parent('label').text()})
		});

		var formFieldsSelector = excludeFormFields ? ':not(.form-fields)' : '' 

		jQuery('#edit_fields_list .custom_fields'+ formFieldsSelector + ' li:not([style="display: none;"]) input:checked').each(function(){
			var obj = {id:jQuery(this).attr('data-id'), name:jQuery(this).attr('name'), label:jQuery(this).parent('label').text()};

			if(jQuery(this).attr('data-type') != ""){
				obj.field_type = jQuery(this).attr('data-type');
				obj.custom_field = true;
				if(jQuery(this).attr('data-type') == "custom_checkbox"){
					obj.operator = "selected";
					obj.type = "boolean";
				}
			}

			// not to push redundant fields
			var isPresent = li_custom.some(function(item) {
				return item.name === obj.name;
			});

			if (!isPresent) {
				li_custom.push(obj);
			}
		});
		return [li_planning, li_custom]
	};

	methods.hasUnusedStatusRows = function(){
		var has_empty_status = false, rule_items = jQuery('#change-rule-items');
		
		rule_items.find('label.error').remove();
		rule_items.find('> .change-rule-item:not(:first-child)').each(function(){
			var elm = jQuery(this);
			if(rule_items.find('.option[data-id="'+elm.attr('data-id')+'"]').length == 0){
				has_empty_status = true;
				elm.prepend('<label class="error">'+I18n.t("js_translations.change_lifecycle.unused_status_warning_msg")+'</label>')
			}
		});
		if(has_empty_status)
			jQuery.scrollTo('#change-rule-items label.error:first');
		return has_empty_status;
	};

	methods.populateFieldsList = function(){
		privateApiAjax({
			url: changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.FIELDS_API_URL, {}),
			type: 'GET',
			success: function(res){
				fieldInfo = res;
				jQuery.each(res.fields_data.default_fields, function() {
					 if (changeLifecycleMethods.change_lifecycle_sidebar_label[this.name.replace('_id','')])
					 	this.label = changeLifecycleMethods.change_lifecycle_sidebar_label[this.name.replace('_id','')];
				     else
				     	this.label = I18n.t("js_translations.change_lifecycle.default_fields." + ((this.name == 'department_id' && isMSP) ? 'company' : this.name));
					 });

				jQuery('#edit_fields_list').html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.MANDATORY_FIELDS]({ planning_fields: res.fields_data.planning_fields, custom_fields: res.fields_data.default_fields.concat(res.fields_data.custom_fields || []), edit: true}));
			}
		})
	};

	methods.setSavedFieldsData = function(opt_id, row_id, status_id){
		var fields_obj = changeLifecycleMethods.fieldsObj(opt_id, row_id);

		if (fields_obj[0].entry_criteria && fields_obj[0].entry_criteria.length) { // shouldn't proceed if entry_criteria is an empty array. it will create issues in filteredFields method (we have lot of accounts in the production with empty array)
			var filteredFields = changeLifecycleMethods.filteredFields(fields_obj[0]);
			changeLifecycleMethods.checkSelectedFields(filteredFields[0], filteredFields[1], status_id);
		}
		jQuery('#fields_list-done').trigger('click');
	};

	methods.markLockedFields = function (status_id) {
        var list = jQuery('#edit_fields_list .markable');
        list.find('li input').attr("disabled", false).siblings(".ficon-lock-2").hide();
        list.find('.disable_label.muted').removeAttr('class');
        var lock_config = save_draft_json.state_flow.state_properties["field_lock_config"] || {};
        var locked_fields = lock_config[status_id];
        if(locked_fields != undefined && locked_fields.length != 0) {
            jQuery.each(locked_fields, function(){
                var element = list.find('li input[data-id="'+this+'"]');
                jQuery(element).attr("disabled", true).siblings('.ficon-lock-2').show();
                jQuery(element).parent('label').addClass("disable_label muted");
            });
            if(locked_fields.indexOf(-5) != -1)
            	jQuery('#cb_approval_status').attr('disabled', 'disabled').parent('label').addClass('muted').find('.ficon-lock-2').show();
            else
        		jQuery('#cb_approval_status').removeAttr('disabled').parent('label').removeClass('muted').find('.ficon-lock-2').hide();
        }
        else{
        	jQuery('#cb_approval_status').removeAttr('disabled').parent('label').removeClass('muted').find('.ficon-lock-2').hide();
        }
    };

	methods.getSelectedFieldsData = function(){
		var planning_fields = [], custom_fields = [];

		jQuery('#selected_fields_list .planning_fields li').each(function(){
			var elm = jQuery(this);
			planning_fields.push({name:elm.attr('data-name'), label:elm.text()});
		});

		jQuery('#edit_fields_list .custom_fields:not(.form-fields) li:not([style="display: none;"]) input:checked').each(function(){
			var elm = jQuery(this),
				obj = {id:elm.attr('data-id'), name:elm.attr('name'), label:elm.parent().text()};
			
			if(elm.attr('data-type') != ""){
				obj.custom_field = true;
				if(elm.attr('data-type') == "custom_checkbox"){
					obj.operator = "selected";
					obj.type = "boolean";
				}
			}
			if(elm.prop('disabled'))
				obj.required = true;
			
			custom_fields.push(obj);
		});

		return [planning_fields, custom_fields]
	};

	methods.checkSelectedFields = function(planning_fields, custom_fields, status_id){
		var planning_fields = planning_fields || [], custom_fields = custom_fields || [],
			fields = planning_fields.concat(custom_fields), list = jQuery('#edit_fields_list');

		var selected_fields = custom_fields.map(function (field) {
			return field.name;
		});
		var allFields = (fieldInfo.fields_data.default_fields || []).concat(fieldInfo.fields_data.custom_fields || []);
		allFields.forEach(function (field) {
			if (selected_fields.indexOf(field.name) !== -1) {
				field.selected = true;
			}
		});

		list.html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.MANDATORY_FIELDS]({
			planning_fields: fieldInfo.fields_data.planning_fields,
			custom_fields: allFields,
			edit: true
		}));
		
		jQuery.each(fields, function(){
			list.find('li:not([style="display: none;"]) input[name="'+this.name+'"]').prop('checked', true);
		});

		changeLifecycleMethods.handleClosureFields(parseInt(status_id) === 6);
	};

	methods.initChevron = function(){
		var container = jQuery('#chevron-container'), chevron_width = 0, 
			list = container.find('.chevron-list'),
			controls = container.find('.chevron-controls'),
			left_control = jQuery('#chevron_control_left'),
			right_control = jQuery('#chevron_control_right'),
			rtl_ms_edge = (ItilUtil.isRTL && jQuery.browser.msedge) ? -1 : 1;

		list.find('li').each(function(){ // Get all statuses width
			chevron_width = chevron_width + jQuery(this).width();
		}).end().width(chevron_width);

		if(chevron_width > 900){
			container.addClass('has-controls');
			controls.show();
			if(ItilUtil.isRTL)
				left_control.addClass('active');
			else
				right_control.addClass('active');
		}
		else{
			var modal_width = (chevron_width > 520) ? chevron_width + 70 : 520;
			jQuery('#publish_chevron_modal').width(modal_width).css(ItilUtil.isRTL ? 'margin-right' : 'margin-left', -modal_width/2);
			controls.hide();
			container.removeClass('has-controls');
		}

		jQuery('.chevron-controls').click(function(){
			var wrapper = container.find('.chevron-scroll-wrapper'), _this = jQuery(this),
				wrapper_width = wrapper.width(),
				list_width = wrapper.find('.chevron-list').width() + 25;

			_this.addClass('disabled'); // Prevent multiple clicks

			jQuery('.chevron-scroll-wrapper, .chevron-list').animate({
				scrollLeft : wrapper.scrollLeft() + ((-wrapper_width + 300) * ((_this.attr('id') == 'chevron_control_left') ? 1 : -1)) * rtl_ms_edge
			}, 500, function(){

				var wrapper_scroll = wrapper.scrollLeft();
				controls.removeClass('active disabled');

				if(ItilUtil.isRTL){

					if(wrapper_scroll == 0){ // Start
						right_control.removeClass('active');
					}
					else{
						if(jQuery.browser.chrome || jQuery.browser.msie){
							left_control.addClass('active');
						}
						else{
							right_control.addClass('active');
						}
					}

					if(list_width == wrapper_scroll + wrapper_width){ // End
						if(jQuery.browser.chrome || jQuery.browser.msie){
							left_control.addClass('active');
						}
						else{
							left_control.removeClass('active');
						}
					}
					else{
						if(jQuery.browser.chrome || jQuery.browser.msie){
							right_control.addClass('active');
						}
						else{
							left_control.addClass('active');
						}
					}

					// Firefox and Safari
					if(wrapper_scroll == wrapper_width - list_width){
						left_control.removeClass('active');
					}
				}
				else{
					if(wrapper_scroll == 0){ // Start
						left_control.removeClass('active');
					}
					else{
						left_control.addClass('active');
					}
					
					if(list_width == wrapper_scroll + wrapper_width){ // End
						right_control.removeClass('active');
					}
					else{
						right_control.addClass('active');
					}
				}
			});
		});

		ItilUtil.handleEllipsis('#chevron-container');
	};

	methods.getPublishedData = function(){
		if(state_flow_data.state_flow.status == parseInt(CHANGE_LIFECYCLE_CONSTANTS.DRAFT_STATE))
			var id = state_flow_data.state_flow.parent_id;
		else
			var id = state_flow_data.state_flow.id;

		privateApiAjax({
			url: changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.SHOW_STATE_FLOW_API_URL, {"{id}": id}),
			dataType: "json",
			success: function(res){
				published_data = res;
				jQuery('#published_details_modal-content').html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.SHOW]({data: res, get_status_name: status_data, hide_info: true}))
														.find('#change-rule-items').removeAttr('id');
			}
		});
	}

	methods.removeHighlight = function() {
        jQuery('.change-rule-head.lock-status-highlight').removeClass('lock-status-highlight');
	};

	methods.removeSelectTransition = function(){
		var select_elms = jQuery('#change-rule-items .select-transition');

		jQuery('.modal-overlay').hide();
		jQuery('.option.active').removeClass('active');
		jQuery('#transition_conditions input').prop('checked', false);
		
		if(select_elms.length != 0){
			select_elms.remove();

			jQuery('#change-rule-items > .change-rule-item').each(function(){
				changeLifecycleMethods.generateArrows(this);
			});
		}
	};

	methods.hideConditionData = function(container){
		var conditions = container.find('#transition_conditions');

		conditions.find('[style]').removeAttr('style').end()
				.next('.field-details').removeClass('pt10').find('> .separator').show();

		if(conditions.find('input:checked').length)
			conditions.find('input:not(:checked)').parent('label').hide();
		else
			conditions.find(':not(p)').hide().end().next('.field-details').addClass('pt10').find('> .separator').hide();
	};

	methods.handleClosureFields = function(is_closure){
		var closure_fields = jQuery('#edit_fields_list input[required_for_closure]:not([required_field])');
		
		closure_fields.prop('checked', is_closure);
		
		if(is_closure)
			closure_fields.closest('li').show().end().end()
					.find('li[required_for_closure]').hide();
		else
			closure_fields.closest('li').hide().end().end()
					.find('li[required_for_closure]').show();			
	};

	methods.getUpdatedStatusLabel = function(status, updated_at){
		var label = '';
		if(status == CHANGE_LIFECYCLE_CONSTANTS.INACTIVE_STATE)
			label = 'deactivated_on';
		else if(status == CHANGE_LIFECYCLE_CONSTANTS.DRAFT_STATE)
			label = 'updated_on';
		else if(status == CHANGE_LIFECYCLE_CONSTANTS.TYPE_NA)
			label = 'disabled_on';
		else
			label = 'activated_on';

		return I18n.t('js_translations.change_lifecycle.'+label, {date: updated_at });
	};

	methods.hasCloseTransition = function (status_id) {
        var transition_list = state_flow_data.state_flow.transitions[status_id] || [];
        var added_transitions = save_draft_json.state_flow.transitions.added[status_id];
        var removed_transitions = save_draft_json.state_flow.transitions.removed;
        var tList = transition_list.concat(added_transitions);
        var hasCloseTransition = false;
        jQuery.each(tList, function() {
            if(removed_transitions.indexOf(this.id) !== -1)
                return true;
            if(this.to_state === closedStatus) {
               hasCloseTransition = true;
               return false;
           }
        });
        return hasCloseTransition;
    };

	methods.construct_mandatory_fields = function(status_id) {
        var mandatory_fields = [];
        var transition_list = state_flow_data.state_flow.transitions[status_id] || [];
        var added_transitions = save_draft_json.state_flow.transitions.added[status_id];
        var removed_transitions = save_draft_json.state_flow.transitions.removed;

		if(added_transitions !== undefined) {
            transition_list = transition_list.clone();
            jQuery.each(added_transitions, function() {
            	var added_transition = this;
                var subArray = jQuery.grep(transition_list, function (element, index) {
                    return added_transition.to_state == element.to_state;
                });
                (subArray.length) ? subArray[0].entry_criteria = added_transition.entry_criteria : transition_list.push(added_transition);
            });
		}
        jQuery.each(transition_list, function() {
            if(removed_transitions.indexOf(this.id) !== -1)
                return true;
            var criteria = this.entry_criteria;
            if(criteria && criteria.constructor === Array) {
                jQuery.each(criteria, function() {
                    var fields = this.fields;
                    var nameParam = this.name;
					if(fields != undefined) {
                        jQuery.each(fields, function (id, obj) {
                            mandatory_fields.push(id);
                        })
					} else if (nameParam != undefined) {
                        mandatory_fields.push(CHANGE_LIFECYCLE_CONSTANTS.FIELD_ID_MAP[nameParam]);
					}
                });
            }
        });
        return mandatory_fields;
	};

	methods.removeClosureFieldsFromLock = function (statusId) {
		var field_lock_obj = save_draft_json.state_flow.state_properties["field_lock_config"];
		
		if(field_lock_obj){
			var lockedFields = field_lock_obj[statusId];
        	var remainingFields = jQuery(lockedFields).not(closureFields).get();
        	save_draft_json.state_flow.state_properties["field_lock_config"][statusId] = remainingFields;
        }
    };

	return methods;
})();

jQuery(document).ready(function(){

	var lifecycle_page = jQuery('.change-lifecycle-page'),
		edit_page = lifecycle_page.find('.edit-page'),
		ids = changeLifecycleMethods.ids_list();

	changeLifecycleMethods.populateFieldsList();

	// Expand or Collapse transitions
	lifecycle_page.on('click', '#change-rule-items .change-rule-head',function(){
		jQuery(this).next('.change-rule').toggleClass('expand-view');
	});
	
	jQuery(document).on('click', "#publish_draft-submit", function() {
		changeLifecycleMethods.publishDraft(jQuery(this).attr('url'), jQuery(this).attr('type'));
	});

	jQuery(document).on('click', '#publish_lifecycle',function(event){
		event.preventDefault();
		changeLifecycleMethods.triggerPublish();
	});

	jQuery(document).on('change', ".status_select", function(){
		newStatus = parseInt(jQuery(this).val());
		oldStatus = parseInt(jQuery(this).parents(".control-group").find("a.count_note").attr("data-status"));
		stateChangeMap[oldStatus] = newStatus;
	});

	// Reset status mapping
	jQuery(document).on('click', '#publish_draft .modal-header .close, #publish_draft-cancel', function(){
		stateChangeMap = {};
	});

	// Show Modal - Delete status
	edit_page.on('click', '.change-rule-head .ficon-delete', function(event){
		event.stopPropagation();
		jQuery(ids.triggerDeleteStatus).trigger('click');
		jQuery(ids.deleteStatusModal+'-submit').attr('data-id', jQuery(this).closest('.change-rule-item').attr('data-id'));
	});

	// Delete Status
	lifecycle_page.on('click', ids.deleteStatusModal+'-submit', function(event){
		var data_id = parseInt(jQuery(this).attr('data-id'));
		jQuery(ids.deleteStatusModal).modal('hide');
		save_draft_json.state_flow.state_list.splice(save_draft_json.state_flow.state_list.indexOf(data_id),1)
		
		jQuery('#change-rule-items .option[data-id="'+data_id+'"], .change-rule-item[data-id="'+data_id+'"] .option[data-id]').each(function(){ // Remove Transitions
			var elm = jQuery(this);
			changeLifecycleMethods.removeTransitionObject(parseInt(elm.attr('data-id')), elm.closest('.change-rule-item').attr('data-id'));
			if(elm.attr('id') != undefined)
				save_draft_json.state_flow.transitions.removed.push(parseInt(elm.attr('id')))
		});
		jQuery('.change-rule-item[data-id="'+data_id+'"]').remove();
		jQuery('#change-rule-items .option[data-id="'+data_id+'"]').remove();
		if(save_draft_json.state_flow.state_properties["field_lock_config"] && save_draft_json.state_flow.state_properties["field_lock_config"][data_id])
        	delete save_draft_json.state_flow.state_properties["field_lock_config"][data_id]
		changeLifecycleMethods.populateNewStatusItems();
		changeLifecycleMethods.updateCreationState();
	});

	// Show Modal - Add Transition
	edit_page.on('click', '.add-transition-link', function(event){
		event.preventDefault();
		var opt = '', selected_transitions = [], change_rule = jQuery(this).closest('.change-rule');

		selected_transitions.push(jQuery(this).closest('.change-rule-item').attr('data-id'));
		change_rule.find('.option').each(function(){
			selected_transitions.push(jQuery(this).attr('data-id'));
		});

		// Populate options
		jQuery('#change-rule-items > .change-rule-item').each(function(){
			var elm = jQuery(this);
			if(selected_transitions.indexOf(elm.attr('data-id')) == -1)
				opt = opt + '<option value="'+elm.attr('data-id')+'">'+elm.find('.change-rule-head > h3').text()+'</option>';
		});

		if(jQuery('#change-rule-items .select-transition').length != 0){
			jQuery('#change-rule-items .select-transition').remove();
		}

		change_rule.addClass('expand-view').append(jQuery('#add-new-transition').html());
		change_rule.find('.select-transition').append('<select id="select-status" placeholder="'+I18n.t("js_translations.select")+'"></select>');
		changeLifecycleMethods.generateArrows(change_rule);

		if(opt == ''){ // No status available
			jQuery(ids.selectStatus).select2('destroy').prop("disabled", true).html('<option value="">'+I18n.t("js_translations.change_lifecycle.no_status")+'</option>').trigger('change').select2();
		}
		else{
			opt = '<option></option>' + opt;
			jQuery(ids.selectStatus).select2('destroy').prop("disabled", false).html(opt).trigger('change').select2().select2('open');
		}
		jQuery('#selected_fields_list').html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.MANDATORY_FIELDS]({ planning_fields: [], custom_fields: [], edit: false}));
		changeLifecycleMethods.markLockedFields(jQuery(this).closest('.change-rule-item').attr('data-id'));
	});

	// Select Transition
	lifecycle_page.on('change', ids.selectStatus, function(){
		var _this = jQuery(this);
		if(_this.val() != ''){
			_this.closest('.option').addClass('active');
			jQuery(ids.triggerAddTransition).trigger('click');
			jQuery(ids.transitionModal+'-submit').attr('data-id', _this.closest('.change-rule-item').attr('data-id')).focus().blur();
			changeLifecycleMethods.handleClosureFields(parseInt(_this.val()) == 6);
			jQuery('#fields_list-done').trigger('click');
		}
	});

	// Add Transition
	lifecycle_page.on('click', ids.transitionModal+'-submit:not(.edit-transition)', function(event){
		var cb_task = jQuery(ids.cb_itil_task).is(':checked'),
			cb_approval = jQuery(ids.cb_approval_status).is(':checked'),
			opt = jQuery(ids.selectStatus+' option:selected'),
			row_id = jQuery(this).attr('data-id'),
			tr = '<div class="option new-option active" data-id="'+opt.val()+'" data-task="'+cb_task+'" data-approval-status="'+cb_approval+'"><i class="arrow-link"><i class="arrow-V"></i><i class="arrow-H"></i><i class="ficon-arrow-right"></i></i><span>'+opt.text()+'<i class="ficon-close-filled"></i></span></div> ',
			fields_data = changeLifecycleMethods.getSelectedFieldsData();

		jQuery('#change-rule-items .change-rule-item[data-id="'+row_id+'"] .change-rule').append(tr);
		jQuery(ids.transitionModal).modal('hide');

		jQuery('.new-option').data({ 'planning_fields': fields_data[0], 'custom_fields': fields_data[1] });

		changeLifecycleMethods.sortTransitions('#change-rule-items .change-rule-item[data-id="'+row_id+'"] .change-rule');

		changeLifecycleMethods.updateTransitionData(opt.val(), cb_task, cb_approval, row_id, fields_data);
		jQuery('#change-rule-items .select-transition').remove();
		changeLifecycleMethods.generateArrows('#change-rule-items .change-rule-item[data-id="'+row_id+'"] .change-rule');

		if(opt.val() == closedStatus) {
            changeLifecycleMethods.removeClosureFieldsFromLock(row_id);
        }

		setTimeout(function(){
			jQuery('.new-option').removeClass('new-option active');
		},500);
	});

	// Show Modal - Edit Transition
	lifecycle_page.on('click', '.option[data-id]', function(){
		var elm = jQuery(this),
			data_planning_fields = elm.data('planning_fields'),
			data_custom_fields = elm.data('custom_fields');

		if(elm.closest('.modal-body').attr('id') != 'published_details_modal-content'){ // View Published details
			elm.addClass('active').closest('.change-rule').addClass('expand-view');
			changeLifecycleMethods.generateArrows('#change-rule-items .change-rule-item[data-id="'+elm.closest('.change-rule-item').attr('data-id')+'"] .change-rule');
			jQuery(ids.triggerAddTransition).trigger('click');
		}
		jQuery('#selected_fields_list').html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.MANDATORY_FIELDS]({ planning_fields: data_planning_fields, custom_fields: data_custom_fields, edit: false}));
		
		changeLifecycleMethods.handleClosureFields(parseInt(elm.attr('data-id')) == 6);

		changeLifecycleMethods.setSavedFieldsData(elm.attr('id'), elm.closest('.change-rule-item').attr('data-id'), elm.attr('data-id'));

        changeLifecycleMethods.markLockedFields(elm.closest('.change-rule-item').attr('data-id'));
		jQuery(ids.transitionModal+'-submit').attr({
			'data-id': elm.closest('.change-rule-item').attr('data-id'),
			'data-option-id': elm.attr('data-id')
		}).addClass('edit-transition');

		jQuery(ids.cb_itil_task).prop('checked', elm.attr('data-task') == "true");
		jQuery(ids.cb_approval_status).prop('checked', elm.attr('data-approval-status') == "true");

		if(elm.closest('.modal-body').attr('id') == 'published_details_modal-content'){ // View Published details
			var container = jQuery(ids.transitionModal),
				content = jQuery('#published_details_modal-content');

			content.append(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.PUBLISHED_DETAILS])
					.find('#published_details_html').append(container.find('#transition_conditions').clone())
													.append(container.find('.field-details').clone())
					.find('#show_fields_list').remove().end()
					.find('#selected_fields_list').removeAttr('id').end()
					.find('.transition-items input').removeAttr('id').end()
					.find('input').prop('disabled', true).end().end()
					.find('#state_flow_info').html('<b>'+elm.closest('.change-rule-item').find('.change-rule-head > h3').text()+'</b> '+I18n.t("js_translations.change_lifecycle.to")+' <b>'+elm.find('span').text()+'</b>');
			
			changeLifecycleMethods.hideConditionData(content);
		}

		if(jQuery(ids.transitionModal).hasClass('readonly') || jQuery(ids.transitionModal+'-content').find('>.readonly').length)
			changeLifecycleMethods.hideConditionData(jQuery(ids.transitionModal));
	});

	lifecycle_page.on('click', ids.lockModel+'-submit', function () {
		var locked_fields = [];
		changeLifecycleMethods.removeHighlight();
        var status_id = jQuery(this).data('id');
		jQuery('#locked_fields_list input:checked').each(function () {
        	locked_fields.push(jQuery(this).data('id'));
        });
        var lock_config = save_draft_json.state_flow.state_properties["field_lock_config"];
        if(lock_config == undefined) {
            save_draft_json.state_flow.state_properties["field_lock_config"] = {};
        }
        save_draft_json.state_flow.state_properties["field_lock_config"][status_id] = locked_fields;
        var icon = jQuery('#change-rule-items .change-rule-item[data-id="'+status_id+'"]').find('.ficon-lock-fields');
        if(locked_fields.length >= 1)
            icon.removeClass('no_lock_style');
		else
            icon.addClass('no_lock_style');
        jQuery(ids.lockModel).modal('hide');

    });
	// Edit Transition
	lifecycle_page.on('click', '.edit-transition'+ids.transitionModal+'-submit', function(event){
		var cb_task = jQuery(ids.cb_itil_task).is(':checked'),
			cb_approval = jQuery(ids.cb_approval_status).is(':checked'),
			fields_data = changeLifecycleMethods.getSelectedFieldsData(),
			elm = jQuery(this);

		jQuery('#change-rule-items .change-rule-item[data-id="'+elm.attr('data-id')+'"] .option[data-id="'+elm.attr('data-option-id')+'"]')
					.attr({ 'data-task' : cb_task, 'data-approval-status': cb_approval })
					.data({ 'planning_fields': fields_data[0], 'custom_fields': fields_data[1] });

		jQuery(ids.transitionModal).modal('hide');

		changeLifecycleMethods.updateTransitionData(elm.attr('data-option-id'), cb_task, cb_approval, elm.attr('data-id'), fields_data);
		changeLifecycleMethods.generateArrows('#change-rule-items .change-rule-item[data-id="'+elm.attr('data-id')+'"] .change-rule');
		setTimeout(function(){
			jQuery('.option.active').removeClass('active');
		},500);
	});

	// Creation state details modal
	lifecycle_page.on('click', '.creation-state', function(event){
		var elm = jQuery(this);
		jQuery('#fields_list-done').trigger('click');
		if(elm.closest('.modal-body').attr('id') == 'published_details_modal-content'){ // View Published details
			var container = jQuery(ids.transitionModal),
				content = jQuery('#published_details_modal-content');

			content.append(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.PUBLISHED_DETAILS])
					.find('#published_details_html').append(container.find('#transition_conditions').clone())
													.append(container.find('.field-details').clone())
					.find('#transition_conditions').removeAttr('id').find('> div').remove().end().end()
					.find('p').text(I18n.t("js_translations.change_lifecycle.allow_change_created")).end()
					.find('.field-details').addClass('pt10').find('> .separator').remove().end().end()
					.find('#show_fields_list').remove().end()
					.find('#selected_fields_list').removeAttr('id').end()
					.find('.transition-items input').removeAttr('id').end()
					.find('input').prop('disabled', true).end().end()
					.find('#state_flow_info').html('<b>'+I18n.t("js_translations.change_lifecycle.for_change_creation")+'</b>');
		}
		else{
			elm.addClass('active');
			jQuery(ids.triggerAddTransition).trigger('click');
			jQuery(ids.transitionModal).addClass('fields-only-view');
		}	
	});

	// Show Modal - Delete Transition
	edit_page.on('click', '.ficon-close-filled', function(event){
		event.stopPropagation();
		jQuery(ids.triggerDeleteTransition).trigger('click');
		changeLifecycleMethods.setAttrForDelete(ids.deleteTransitionModal+'-submit', jQuery(this));
	});

	// Show Modal - Delete Transition inside modal edit
	lifecycle_page.on('click', '#transition_modal-overlay-delete', function(){
		jQuery(ids.transitionModal+' '+ids.modalOverlay).show();
	});

	// Delete Transition
	lifecycle_page.on('click', ids.deleteTransitionModal+'-submit', function(){
		jQuery(ids.deleteTransitionModal).modal('hide');
		changeLifecycleMethods.deleteTransitionPill(jQuery(this));
	});

	// Hide modal content overlay when ESC key is pressed
	jQuery(document).on('keyup', function(event){
  		if(event.keyCode == 27){
  			changeLifecycleMethods.removeSelectTransition();
            changeLifecycleMethods.removeHighlight();
  			stateChangeMap = {}; // Reset status mapping
  		}
	});

	// Hide modal content overlay when close icon is clicked
	jQuery(document).on('click', ids.transitionModal+ ' .modal-header .close', function(){
		changeLifecycleMethods.removeSelectTransition();
	});

	// Remove Transition Select box
	jQuery(document).on('click', function(event){
		var select_elms = jQuery('#change-rule-items .select-transition');

		if(select_elms.length != 0){ // Has select
			if(event.target.className == 'add-transition-link'){
				if(select_elms.length > 1)
					jQuery('.select2-container:not(.select2-container-active)').closest('.option').remove();
			}
			else{
				if(event.target.id != "trigger_add_transition" && !jQuery(ids.transitionModal+'-submit:not(.edit-transition)').is(':visible'))
					select_elms.remove();
			}
			jQuery('#change-rule-items > .change-rule-item').each(function(){
				changeLifecycleMethods.generateArrows(this);
			});
		}
	});

	// Add new status
	edit_page.on('click', '#add-new-status .dropdown-menu a', function(event){
		event.preventDefault();

		var new_status_row = jQuery('#clone_new_status').clone(),
			elm = jQuery(this);
		
		new_status_row.removeAttr('id').attr('data-id', elm.attr('data-id')).find('h3').text(elm.text());
		jQuery('#change-rule-items').append(new_status_row);

		changeLifecycleMethods.populateNewStatusItems();
		if(save_draft_json.state_flow.state_list == null){
			save_draft_json.state_flow.state_list = []
		}
		save_draft_json.state_flow.state_list.push(parseInt(elm.attr('data-id')))
		save_draft_json.state_flow.transitions.added[elm.attr('data-id')] = [];
		changeLifecycleMethods.updateCreationState();
	});

	// Show Reorder UI
	edit_page.on('click', ids.reorderStatuses+'-btn', function(){
		edit_page.addClass('reorder-statuses').find('#change-rule-items .change-rule-head > h3').prepend('<i class="ficon-rearrange"></i>');

		jQuery('#change-rule-items').sortable({
			containment: 'parent',
			handle: '.change-rule-head',
			items: '> .change-rule-item',
			revert: true
		});
	});

	// Cancel Reorder
	edit_page.on('click', ids.reorderStatuses+'-cancel', function(){
		// Revert order
		var items = jQuery('#change-rule-items > .change-rule-item'), elements = [];
		jQuery.each(save_draft_json.state_flow.state_list, function(k, v) {
		    elements.push(items.filter('[data-id="'+v+'"]'));
		});
		jQuery('#change-rule-items').html(elements);
		edit_page.find('.ficon-rearrange').remove().end().removeClass('reorder-statuses');
	});

	// Save order
	edit_page.on('click', ids.reorderStatuses+'-save', function(){
		var order = [];
		jQuery('#change-rule-items > .change-rule-item').each(function(){ // Get statuses order
			order.push(parseInt(jQuery(this).attr('data-id')));
		});
		save_draft_json.state_flow.state_list = order;

		jQuery('#change-rule-items > .change-rule-item').each(function(){ // Sort transitions based on new order
			changeLifecycleMethods.sortTransitions(jQuery(this).find('.change-rule'));
			changeLifecycleMethods.generateArrows(this);
		});
		edit_page.find('.ficon-rearrange').remove().end().removeClass('reorder-statuses');
		changeLifecycleMethods.updateCreationState();
	});

	// Prevent expand / collapse
	edit_page.on('click', '.change-rule-head .ficon-rearrange', function(event){
		event.stopPropagation();
	});

	// Prevent #
	lifecycle_page.on('click', '#trigger_add_transition, #trigger_delete_status, #trigger_delete_transition', function(event){
		event.preventDefault();
	});

	// Save lifecycle
	lifecycle_page.on('click', '#save_lifecycle', function(event){
		event.preventDefault();
		
		var url = '', type = '', msg_type = '';

		if(state_flow_data.state_flow.status == parseInt(CHANGE_LIFECYCLE_CONSTANTS.DRAFT_STATE)){
			url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.UPDATE_DRAFT_API_URL, {"{id}": state_flow_data.state_flow.id});
			type = 'PUT';
			msg_type = 'draft_updated';
		}
		else{ // Create draft
			url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.CREATE_DRAFT_API_URL, {}), type = 'POST';
            save_draft_json.state_flow.parent_id = state_flow_data.state_flow.id;
			changeLifecycleMethods.collectTransitionData();
			msg_type = 'draft_created';
		}
		save_draft_json["token"] = state_flow_data.state_flow.updated_at_token;
		var data_json = JSON.stringify(save_draft_json);
		privateApiAjax({
			type: type,
			url: url,
			data: data_json,
			contentType: "application/json",
			success: function(res){
				var show_api_url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.SHOW_STATE_FLOW_API_URL, {"{id}": res.state_flow.id}),
					edit_page_url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.EDIT_STATE_FLOW_URL, {"{id}": res.state_flow.id});
				history.pushState("", "", edit_page_url);
				changeLifecycleMethods.renderTemplate(show_api_url, '#change-lifecycle-details', CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.EDIT, '#change_type', true);

				toastr.success(I18n.t("js_translations.change_lifecycle."+msg_type));
				// Reset json data for update
				save_draft_json = res;
				state_flow_data = res;
				delete save_draft_json.state_flow.id;
				delete save_draft_json.state_flow.last_updated_user;
				delete save_draft_json.state_flow.status;
				delete save_draft_json.state_flow.updated_at;
				save_draft_json.state_flow.transitions = { "added": {}, "removed": [] };
				jQuery('body > #publish_draft').remove();
			}, 
			error: function(res) {
				if(msg_type == 'draft_created'){
					jQuery('#trigger_save_draft_error').trigger('click');
                    jQuery('#save_draft_error-submit').attr('href', changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.LIFECYCLE_LIST_URL, {})).removeAttr("data-submit");
                    jQuery('#save_draft_error-cancel').hide();
				}
				else{
                	__operation = 'save_draft';
					jQuery('#trigger_out_of_sync').trigger('click');
				}
			}
		});
	});
    lifecycle_page.on('click', '#out_of_sync-cancel', function() {
        location.reload();
    });

	lifecycle_page.on('click', '#out_of_sync-submit', function() {
        save_draft_json["skip_sync_error"] = true;
        jQuery('#out_of_sync').modal('hide');
        if(__operation == 'publish_draft') {
           changeLifecycleMethods.publishDraft(jQuery(this).attr('url'), jQuery(this).attr('type'));
		} else if (__operation == 'save_draft') {
            jQuery('#save_lifecycle').trigger('click');
		}
	});

	// Publish inside chevron modal
	lifecycle_page.on('click', '#publish_chevron_modal-submit', function(){
		changeLifecycleMethods.publishDraft(jQuery(this).attr('url'), jQuery(this).attr('type'));
		jQuery('#publish_chevron_modal').modal('hide');
	});

	// View Published lifecycle detials
	edit_page.on('click', '#view_published_detials', function(){
		jQuery('#trigger_published_details').trigger('click');
		changeLifecycleMethods.getPublishedData();
	});

	// Hide Published lifecycle transition detials
	lifecycle_page.on('click', '#hide_published_details', function(){
		jQuery('#published_details_modal-content .modal-overlay').remove();
		jQuery('#edit_fields_list input:not([disabled])').prop('checked', false);
		jQuery('#transition_conditions input').prop('checked', false);
	});

	// Reset checkboxes
	lifecycle_page.on('click', '#published_details_modal .close', function(){
		jQuery('#edit_fields_list input:not([disabled])').prop('checked', false);
		jQuery('#transition_conditions input').prop('checked', false);
	});

	// Show fields list
	lifecycle_page.on('click', '#show_fields_list',function(){
		jQuery(this).closest('.modal-body').find('.modal-overlay').show();
	});

	// Hide fields list
	lifecycle_page.on('click', '#fields_list-cancel',function(){
		jQuery(this).closest('.modal-overlay').hide();
	});

	// Add or Remove fields
	lifecycle_page.on('click', '#fields_list-done',function(){
		var li_fields = changeLifecycleMethods.getCheckedFieldsData();

		jQuery('#selected_fields_list').html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.MANDATORY_FIELDS]({ planning_fields: li_fields[0], custom_fields: li_fields[1], edit: false}));

		jQuery(this).closest('.modal-overlay').hide();
	});

	// Show lock fields modal
	lifecycle_page.on('click', '.change-rule-head .ficon-lock-fields', function(event){
		event.stopPropagation();
        var status_id = jQuery(this).closest('.change-rule-item').data('id');
        var lock_config = save_draft_json.state_flow.state_properties["field_lock_config"] || {};
        var locked_fields = lock_config[status_id];
        var all_planning_fields = fieldInfo.fields_data.planning_fields;
        var all_approval_fields = fieldInfo.fields_data.approval_fields;
        var all_custom_fields = fieldInfo.fields_data.default_fields.concat(fieldInfo.fields_data.custom_fields || [])
        var locked_approval_fields, locked_planning_fields, locked_custom_fields = [];
        var is_edit = lifecycle_page.find('.edit-page').length;

		if(locked_fields != undefined && locked_fields.length > 0) {
            locked_planning_fields = jQuery.map(all_planning_fields, function( obj, i ) {
                if(locked_fields.indexOf(obj.id) != -1) {return obj}
            });
            locked_custom_fields = jQuery.map(all_custom_fields, function( obj, i ) {
                if(locked_fields.indexOf(obj.id) != -1) {return obj}
            });
            locked_approval_fields = jQuery.map(all_approval_fields, function( obj, i ) {
                if(locked_fields.indexOf(obj.id) != -1) {return obj}
            });
		}

        if(is_edit){
        	var hasClosedTransition = changeLifecycleMethods.hasCloseTransition(status_id);
        	var list = jQuery('#locked_fields_list');
	        var selectedFields = lock_config[status_id];
			
        	if(jQuery(this).closest('.modal-body').attr('id') == 'published_details_modal-content'){
        		list.html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.LOCK_FIELDS]({status_id: status_id,
					approval_fields: locked_approval_fields, planning_fields: locked_planning_fields, custom_fields: locked_custom_fields, edit: false }));

        		jQuery('#published_details_modal-content').append(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.PUBLISHED_DETAILS])
        			.find('#published_details_html').html(list.html());
        	}
        	else{
        		jQuery("#trigger_lock_fields").click();
                jQuery(this).closest(".change-rule-head").addClass("lock-status-highlight");
        		jQuery(ids.lockModel+'-submit').attr('data-id', status_id);

        		list.html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.LOCK_FIELDS]({status_id: status_id,
	            	approval_fields: all_approval_fields, planning_fields: all_planning_fields, custom_fields: all_custom_fields,
	            	has_closed_transition: hasClosedTransition, edit: true}));
        	}

			if(selectedFields != undefined) {
	            jQuery.each(selectedFields, function(){
	                list.find('li input[data-id="'+this+'"]').prop('checked', true);
	            });
			}
	        list.find('li input').attr("disabled", false).siblings(".ficon-warning").hide();
			var mandatory_fields = changeLifecycleMethods.construct_mandatory_fields(status_id);
	        jQuery.each(mandatory_fields, function(){
	            var element = list.find('li input[data-id="'+this+'"]');
	            element.parent('label').addClass("muted");
	            element.attr("disabled", true).siblings('.ficon-warning').show();
	        });

	        // Lock closure mandatory fields here
			if(hasClosedTransition) {
                jQuery.each(closureFields, function(){
                    var element = list.find('li input[data-id="'+this+'"]');
                    element.parent('label').addClass("muted");
                    if(element.attr('checked')) {
                        element.click();
					}
                    element.attr("disabled", true).siblings('.ficon-warning').show();
                });
			}
        }
        else{
        	jQuery("#trigger_lock_fields").click();
            jQuery(this).closest(".change-rule-head").addClass("lock-status-highlight");
        	jQuery("#lock_modal-submit").hide();

	        jQuery('#locked_fields_list').html(JST[CHANGE_LIFECYCLE_CONSTANTS.TEMPLATES.LOCK_FIELDS]({status_id: status_id,
					approval_fields: locked_approval_fields, planning_fields: locked_planning_fields, custom_fields: locked_custom_fields, edit: false }));
        }
    });

    // Remove highlight when lock model is closed.
    jQuery(document).on('click', ids.lockModel+ ' .modal-header .close', function(){
        changeLifecycleMethods.removeHighlight();
    });

    // Update change type description
	jQuery(document).on('click', '#edit_description-submit', function(event) {
		event.preventDefault();
        var textarea = jQuery('#edit_description-content').find('textarea'),
			url = changeLifecycleMethods.generateUrl(CHANGE_LIFECYCLE_CONSTANTS.UPDATE_API_URL, {"{id}": textarea.attr('data-id')});
        privateApiAjax({
            type: 'PUT',
            url: url,
            data: ItilUtil.protoJSONStringify({ "description": textarea.val() }),
            dataType: "json",
            success: function (res) {
                jQuery('div.changetype-description').text(textarea.val());
                jQuery('#edit_description-cancel').trigger('click');
                toastr.success(I18n.t("js_translations.change_lifecycle.description_updated"));
            },
            error: function (res) {
                jQuery('#edit_description-cancel').trigger('click');
                toastr.error(I18n.t("js_translations.change_lifecycle.description_updated_error"));
            }
        });
    });

	jQuery(window).on('beforeunload', function(){
		if(lifecycle_page.find('.edit-page').length && jQuery(".lifecycle-status").val() != CHANGE_LIFECYCLE_CONSTANTS.TYPE_NA)
			return true;
	});

	jQuery(document).on("pjax:beforeSend", function(e, contents) {
		if(lifecycle_page.find('.edit-page').length){
			jQuery('#nprogress').hide();
			if(confirm(I18n.t("js_translations.change_lifecycle.leave_site_warning_msg"))){
				jQuery('#nprogress').show();
				return true;
			}
			else{
				jQuery('.header-tabs li[data-tab-name="admin"]').addClass('active').siblings().removeClass('active');
				return false;
			}
		}
	});
});
