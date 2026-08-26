function mcw_groupSearch(ev, filtered){
	mcw_populateOptions.bind(this)(ev, filtered);
}

function mcw_agentSearch(ev, filtered){
	var selected_groups = selected_filters.get('group_id');
	// further filtered based on groups selected
	if(!_.isEmpty(agents_in_selected_groups)){
		filtered = _.filter(filtered, function(e){ return _.include(agents_in_selected_groups, e.value) });
	}

	if(selected_groups != undefined && selected_groups.length != 0){
		if(agents_in_selected_groups.length != 0){
			mcw_populateOptions.bind(this)(ev, filtered);
		}else{
			this.dropdown.append(jQuery('<div class="nomatch" />').text(I18n.t('js_translations.task_dashboard.noagents')));
		}
	}else{
		mcw_populateOptions.bind(this)(ev, filtered);
	}
}

function mcw_populateOptions(ev, filtered){
	// if selected is empty append fitered list
	var selected = selected_filters.get(this.name);
	if(!selected){
		_.each(filtered, jQuery.proxy(function(e){
			this.dropdown.append(jQuery('<li data-id="'+e.value+'"><input data-type="'+e.type+'" type="checkbox" value="'+e.value+'" /><label data-ellipsis="true" class="content" title="'+e.name+'"> '+e.name+'</label></li>'));
		}, this));	
	}else{
		var filtered_arr = _.map(filtered, function(e){ return e.value.toString(); });
		var selected_not_in_filtered = _.filter(selected, function(e){ return !_.include(filtered_arr, e); });
		var selected_not_in_filtered_list = _.filter(this.options, function(e){  return _.include(selected_not_in_filtered, e.value.toString()) });
		filtered = jQuery.merge(selected_not_in_filtered_list, filtered);
		_.each(filtered, jQuery.proxy(function(e){
			this.dropdown.append(jQuery('<li data-id="'+e.value+'"><input data-type="'+e.type+'" type="checkbox" '+(_.include(selected, e.value.toString()) ? 'checked': '')+' value="'+e.value+'" /><label data-ellipsis="true" class="content" title="'+e.name+'"> '+e.name+'</label></li>'));
		}, this));
	}
	mcw_bringSelectedToTop(this.dropdown);
	ItilUtil.handleEllipsis();
}

function mcw_applyBtn(e){
	var selected_final = _.map(jQuery(this.dropdown).find('input:checked'), function(e){ return jQuery(e).val() });
	if(selected_final.length != 0){
		selected_filters.set(this.name , selected_final);
	}else{
		selected_filters.unset(this.name);
	}

	if(this.name == "group_id" && jQuery('.task_dashboard_fitlers').attr('data-active') != "mytasks"){
		mcw_populateAgents.bind(this)();
	}

	applied_filters.unset(this.name);
	this.search_dom.val('').trigger('keyup');
	
	getTasks({ on: jQuery('#leftViewMenu').attr('data-active'), applied_filters: _.isEmpty(selected_filters.toObject()) ? '' : selected_filters.toObject() });
}

function mcw_populateAgents(){
	// on apply only the selected group agents should be populated and other selected will be emptied	
	var groups = selected_filters.get(this.name);
	var dropdown = jQuery('.multiselect_checkbox_wrapper.agent ul');
	dropdown.empty();

	if(!groups || _.include(groups, '')){
		agents_in_selected_groups = _.map(task_dashboard_agents, function(e){ return e.value });
	}else{
		agents_in_selected_groups = jQuery.unique(_.chain(agents_in_group).pick(groups).flatten().value());
	}	

	if(!_.isEmpty(agents_in_selected_groups)){
		_.chain(task_dashboard_agents).filter(function(e){ return _.include(agents_in_selected_groups, e.value) }).each(function(e){
			dropdown.append(jQuery('<li data-id="'+e.value+'"><input data-type="'+e.type+'" type="checkbox" value="'+e.value+'"><label data-ellipsis="true" class="content" title="'+e.name+'"> '+e.name+'</label></li>'));
		});
	}else{
		dropdown.append(jQuery('<div class="nomatch" />').text(I18n.t('js_translations.task_dashboard.noagents')));
	}

	selected_filters.unset('owner_id');
	applied_filters.unset('owner_id');
}

function mcw_cancelBtn(e){
	applied_filters.unset(this.name);
	this.search_dom.val('').trigger('keyup');
}

function mcw_bringSelectedToTop(dropdown){
	var dropdown_options = dropdown.find('li');
	var dropdown_options_selected = dropdown.find('input:checked').parents('li');
	// remove border
	dropdown.find('.last').removeClass('last');

	if(dropdown_options_selected.length != dropdown_options.length && dropdown_options.length != 1){
		var detached = dropdown_options_selected.detach();
		dropdown.find('li input:not(:checked)').first().parent().before(detached);
		dropdown_options_selected.last().addClass('last');
	}
}

function mcw_onChecked(e){
	var values = _.map(this.dropdown.find('input:checked'), function(checkbox){return checkbox.value; });
	if(_.isEmpty(values)){
		applied_filters.unset(this.name);	
	}else{
		applied_filters.set(this.name, values);
	}
}

function mcw_selectAllClear(e){
	var type = jQuery(e.target).attr('data-type');
	this.dropdown.find('input:visible').attr('checked', (type == "select_all") ? true : false);
	if(type == "select_all"){
		applied_filters.set(this.name, _.map(this.dropdown.find('input:checked'), function(checkbox){ return checkbox.value; }));
	}else{
		applied_filters.unset(this.name);
	}
}

function unsetAndClearData(){
	selected_filters.unset('group_id');
	selected_filters.unset('owner_id');
	applied_filters.unset('owner_id');
	applied_filters.unset('group_id');
	// reset dropdown options on changing task type
	jQuery('.multiselect_checkbox_wrapper').find('.select2-input').trigger('keyup');
}

function getTasks(data){
	// console.log("applied", applied_filters.toObject(),"selected",selected_filters.toObject());
	var tabname = jQuery('.tabs .active a').attr('data-tab');
	var loadingElement = '<div class="loading-box"></div>';
	jQuery('#task_dashboard .tab-content .active').html(loadingElement);

	if(data.applied_filters != ""){
		data.applied_filters = JSON.stringify(data.applied_filters);
	}

	jQuery.ajax({
		url: '/tasks/filter/'+encodeURIComponent(tabname),
		type: 'POST',
		data: data,
		dataType:"html",
		success: function(res){
			jQuery('.twipsy').hide();
			jQuery('#task_dashboard .tab-content .active').empty().html(res);
			ItilUtil.handleEllipsis();
		},
		error: function(err){
			console.log(err);
		}
	});
}

jQuery(document).ready(function ($) {
	window.applied_filters = $H();
	window.selected_filters = $H();
	window.agents_in_selected_groups = [];

	// init multiselect checkbox plugins
	jQuery('.multiselect_checkbox_wrapper.agent').multiselect_checkbox_wrapper({ name: 'owner_id', button_name: I18n.t('js_translations.agents'), custom_class: 'agents', options: task_dashboard_agents, applyBtn: mcw_applyBtn, cancelBtn: mcw_cancelBtn, onChecked: mcw_onChecked, selectAllClear: mcw_selectAllClear, onSearch: mcw_agentSearch });
	jQuery('.multiselect_checkbox_wrapper.group').multiselect_checkbox_wrapper({ name: 'group_id', button_name: I18n.t('js_translations.groups'), custom_class: 'groups', options: task_dashboard_groups, applyBtn: mcw_applyBtn, cancelBtn: mcw_cancelBtn, onChecked: mcw_onChecked, selectAllClear: mcw_selectAllClear, onSearch: mcw_groupSearch });

	jQuery("#task_dashboard").find('ul#task_dashboard_tabs li > a').on('click', function (e) {
		history.pushState(null, null, jQuery(this).attr('href'));
		$(this).next('.indicator').hide().fadeIn().show();
		// force load tab
		jQuery('.tabs .active').removeClass('active');
		jQuery(this).parent().addClass('active');
		// change content div for active tab type
		jQuery('.itil_task_tabs_content .active').removeClass('active');
		jQuery('.itil_task_tabs_content').find('#'+jQuery(this).attr('data-tab')).addClass('active');

		getTasks({on: jQuery('#leftViewMenu').attr('data-active'), applied_filters: _.isEmpty(selected_filters.toObject()) ? '' : selected_filters.toObject() });
	});

	jQuery('.task_dashboard_fitlers a').on('click', function(e){
		e.preventDefault();
		unsetAndClearData();
		jQuery('.task_dashboard_fitlers a').removeClass('active disabled');
		var current = jQuery(this);
		var current_selected = current.attr('data-filter');
		var active_filter = current.parent().attr('data-active');
		if(current_selected != active_filter){
			jQuery('#task-filter-name').text(current.text());
			jQuery('#leftViewMenu').attr('data-active', current_selected);
			jQuery(this).addClass('active disabled');
			if (current_selected === 'allarchivedticketstasks') {
				//	Archived Tickets task view: Auto-land on 'Completed' Tab when clicked
				jQuery('.tabs a#completed_tab').trigger('click');
			} else {
				getTasks({ on: current_selected, applied_filters: _.isEmpty(selected_filters.toObject()) ? '' : selected_filters.toObject() });
			}
		}
		if(current_selected == 'mygrouptasks'){
			jQuery('.multiselect_checkbox_wrapper.group').multiselect_checkbox_wrapper({ name: 'group_id', button_name: I18n.t('js_translations.groups'), custom_class: 'groups', options: agent_group_info, applyBtn: mcw_applyBtn, cancelBtn: mcw_cancelBtn, onChecked: mcw_onChecked, selectAllClear: mcw_selectAllClear, onSearch: mcw_groupSearch });
		}else{
		    jQuery('.multiselect_checkbox_wrapper.group').multiselect_checkbox_wrapper({ name: 'group_id', button_name: I18n.t('js_translations.groups'), custom_class: 'groups', options: task_dashboard_groups, applyBtn: mcw_applyBtn, cancelBtn: mcw_cancelBtn, onChecked: mcw_onChecked, selectAllClear: mcw_selectAllClear, onSearch: mcw_groupSearch });
		}
		mcw_populateAgents();
		jQuery('.multiselect_checkbox_wrapper.agent').find('.btn').toggleClass('disabled', current_selected == 'mytasks');
		return false;
	});
});