(function($) {
	$(document).ready(function(){

		$('[rel=sla_checkbox]').itoggle({
			checkedLabel: 'On',
			uncheckedLabel: 'Off'
		});

		// Register SLA filter strategy configurations
		strategyUtils.registerStrategy('sla_filter_config', {
			msp: function(context) {
				return {
					searchable_fields: ItilUtil.MSP_SEARCHABLE_FIELDS,
					constructOptionsWithModuleInfo: ItilUtil.constructOptionsWithClientInfo,
					getModuleStatusAndName: ItilUtil.getclientStatusAndName,
					generateCustomLabelForSavedConditions: ItilUtil.handleDeactivatedClient,
					isMspModule: true,
					showFullTextForSelectedPill: true,
					allowEmptyRhs: true,
					search_urls: ItilUtil.getMspSearchUrls(context.current_workspace_id)
				};
			},
			itsm: {
				searchable_fields: ['requested_parent_catalog_item', 'department_id', 'requested_parent_catalog_category', 'responder_id'],
				constructOptionsWithModuleInfo: null,
				getModuleStatusAndName: null,
				generateCustomLabelForSavedConditions: null,
				isMspModule: false,
				showFullTextForSelectedPill: false,
				allowEmptyRhs: false,
				search_urls: {
					'requested_parent_catalog_item': '/search/autocomplete/catalog_items?q=',
					'department_id': '/search/autocomplete/departments?q=',
					'requested_parent_catalog_category': '/search/autocomplete/catalog_item_categories?q=',
					'group_id': '/search/autocomplete/agent_groups?q=',
					'responder_id': '/search/autocomplete/itil_agents?q='
				}
			}
		});

		// Register agent selection strategy configuration
		strategyUtils.registerStrategy('agent_selection_config', {
			msp: {
				includeWorkspaceId: false // MSP doesn't include workspace_id in agent search
			},
			itsm: {
				includeWorkspaceId: true // ITSM includes workspace_id in agent search
			}
		});

		if(!is_default && !bhErmEnabled) {
			lookupDepartment = function(searchString, suggest) {
				new Ajax.Request(autocomplete_departments_url, { 
					parameters: {q: $.trim(searchString)},
					method: 'GET',
					onSuccess: function(response) {
						var resp = response.responseJSON.results.map(function(obj){
							return Object.values(obj || {}).reverse();
						});
						suggest(resp);
					}
				});
			}

			var cachedBackendDepartment = new Autocompleter.Cache(lookupDepartment, {choices: 10, searchKey: 0});
			var cachedLookupDepartment = cachedBackendDepartment.lookup.bind(cachedBackendDepartment);

			var autocomplete_departments = new Autocompleter.MultiValue("autocomplete_departments", cachedLookupDepartment,
				departments, {placeHolder: placeholder['department'] });

			$('.select2-conditions').select2({
				allowClear: true
			});

			jQuery('.add_new_condition .dropdown-toggle').qtip({
				show: {ready: true},
				position: {
				  my: 'left center',
				  at: 'right center',
				},
				style: {
					classes:'sla-policy-tooltip',
				 },
				hide: {
				event: false
				},
				show: {
				event: false
				}
			});

		}
		jQuery(document).on('click', '#sla_filter_component_btn', function(){
			jQuery("#sla_condition_error  .fs-banner").remove();
		});
		agFormatResult = function(result) {
			var email = result.email;
						
			if(email.trim() != "")
				email = "  (" + email + ")";	
			
			return "<b>"+ result.value + "</b><br><span class='select2_list_detail'>" + email + "</span>"; 
		}

		agFormatSelection = function(result) {
			return result.value;
		}
		
		$('.delete').click(function(){
			var current_tr = $(this).parents('tr');
			var table = $(this).parents('table');
			current_tr.find('select.agents_id').select2("val", '');
			current_tr.hide('fast', function() {
				change_levels($(this), $(this).parents('table').data('max-level'), true);
				table.find('.add_next_level .level').html(table.data('max-level') - table.find('tr.escalations:hidden').length + 1);
			});
		});

		//Change levels
		change_levels = function(current_tr, set_level, clear_data) {
			if($(current_tr).get(0) == undefined || set_level == undefined)
				return false;

			var current_type = $(current_tr).data('type');
			var current_level = $(current_tr).data('level');

			//Recursive call
			change_levels($('#' + current_type + '_level_' + (parseInt(current_level)+1)), current_level);

			$(current_tr).data('level', set_level);
			$(current_tr).find('.lb-number').html(set_level);
			$(current_tr).attr('id', $(current_tr).data('type') + "_level_" + set_level);
			$(current_tr).find('select[rel=' + current_type + '_time]')
				.attr('id', "select_" + current_type + "_time_" + set_level);
			$(current_tr).find('label').attr('for', "select_" + current_type + "_time_" + set_level);

			//clear_data is set only for the tr which is deleted
			if(clear_data) {
				generate_select($('#select_'+ current_type +'_time_1'));
				var parent_table = current_tr.parents('table');
				parent_table.append(current_tr);
				parent_table.find('.add_next_level').show('fast');
			}
			return true;
		}

		// Select options created on the fly
		var generate_select = function(current_ele, initialize) {

			if($(current_ele).get(0) == undefined)
		 		return false;
		 	var val;
		 	var parent_tr = $(current_ele).parents('tr');
		 	var ref = parent_tr.data('level');
		 	var type = parent_tr.data('type');
		 	var previous_ele = parseInt(ref) -1;
		 	var next_ele = parseInt(ref) + 1;


			val = (previous_ele) ? $('#select_' + type + '_time_' + previous_ele).val() : -605701;

			var current_val = $(current_ele).val();

			$(current_ele).html("");
			var max_value = $("#" + type + "_time :last-child").val();
			$("#" + type + "_time").children().each(function(){
				if(parseInt($(this).val()) > val || parseInt($(this).val()) == max_value )
					$(current_ele).append($(this).clone());
			});

			initialize ? $(current_ele).val(time[ref]).select2() : $(current_ele).val(current_val).trigger('change', true);
			generate_select($('#select_' + type + '_time_' + next_ele),
											initialize);
		}

		var lastConditionBorder = function() {
			$('.sla_policy_conditions_container .condition.last-child').removeClass('last-child');
			if ($('.sla_policy_conditions_container .condition:visible').length != $('.sla_policy_conditions_container .condition').length)
				$('.sla_policy_conditions_container .condition:visible:last').addClass('last-child');
		}
		var firstLastConditionBorderRadius = function() {
			$('.sla_policy_conditions_container .condition.first-child').removeClass('first-child');
			$('.sla_policy_conditions_container .condition:visible:first').addClass('first-child');
		}

		// Initialization on page load
		generate_select($('#select_resolution_time_1'), true);

		// Changing value recursively if one is changed
		$('[rel=resolution_time]').change(function(event, is_trigger){
			!is_trigger && generate_select(this);
		});

		//Executed upon click of "Add next level" button
  	$('.add_next_level div').click(function(){
			var parent = $(this).parents('table');
			var next_level = parent.find('tr:hidden');

			if(next_level.length) {
				var element = next_level.first();
				//Add validation class and set next availabe time
				element.find('select').val("");
				//Append add_next_level button to last
				parent.append($(this).parents('tr').first());

				if(next_level.length <= 1)
					$(this).parents('tr').hide();

				element.show('fast',function(){
					parent.find('.add_next_level .level').html(parent.data('max-level') - next_level.length + 2); // Current level
				});

				if($(this).data('type') == 'resolution')
					generate_select($('#select_resolution_time_1'));
			}

  	});

		// Hide if not needed
		$('.add_next_level div').each(function(){
			var table = $(this).parents('table');
			var next_level = table.find('tr.escalations:hidden');
			table.find('.add_next_level .level').html(table.data('max-level') - next_level.length + 1);
			if(next_level.length)
				$(this).parents('tr').show();
		});

  	//Hide "Add conditions" button if not needed
  	if($('.sla_policy_conditions_container > .condition:hidden').length) { //Modified for SLA Service Catalog
			$('div.add_new_condition').slideDown('fast');
			lastConditionBorder();
			firstLastConditionBorderRadius();
  	}

  	if(!$('div.condition:visible').length)
  		$('.add_new_condition .dropdown-toggle').qtip('show');

  	$('div.condition:visible').each(function(){
  		$('.condition_list[data-cond=' + $(this).attr('id') + ']').parent().hide();
  	})

  	//Upon change of conditions select dropdown
        $('.sla_policy_conditions_container').on('click', '.condition_list', function(ev) {
			ev.preventDefault();
  		var target = $('#' + $(this).data('cond')); //Gives target div

  		$(this).parents('div.add_new_condition').before(target);
  		target.show();
  		if(!$(".sla_policy_conditions_container > .condition:hidden").length)
  			$('.add_new_condition').not('#add_new_sub_cond').hide(); //Modified for SLA Service Catalog
  		lastConditionBorder();
  		firstLastConditionBorderRadius();
  		$(this).parent().hide();
  	});
  	$('.btn.dropdown-toggle').click(function(){
  		$('.add_new_condition .dropdown-toggle').qtip('hide');
  	});

  	//Executed upon click of delete button click
  	$('.delete_conditions').click(function(){
			var current_div = $(this).parent();
			var cond = current_div.attr('id');

			if(cond == "category") {
				current_div.find("[name='helpdesk_sla_policy[conditions][category][value]']").val("").change();
			}
			else if(cond != "department_id") {
				current_div.find('select.select2-conditions').val("").change();
			}
			else {
				autocomplete_departments.clear();
			}
			current_div.hide();
			$('.add_new_condition').not('#add_new_sub_cond').show();	//Modified for SLA Service Catalog
			$('.condition_list[data-cond=' + cond + ']').parent().show();
			lastConditionBorder();
			firstLastConditionBorderRadius();
		});

		// Reconstruct input field on form submit
		$('form.sla_policy_form').validate({
			onkeyup: false,
			focusCleanup: true,
			focusInvalid: false,
			submitHandler: function(form) {
				validateAndReconstruct(form);
			},
			invalidHandler: function() {
				$('.add_new_condition .dropdown-toggle').qtip('hide');
			}
		});

		function validateAndReconstruct(form) {
			var no_condition = true;
			if(!is_default && !bhErmEnabled) {
				$('[name*="helpdesk_sla_policy[conditions]"]').each(function() {
					if($(this).val())
						no_condition = false
				});
			}
			if(!is_default && bhErmEnabled){
				if(jQuery('.filter-list').children().length == 0){
					jQuery('#sla_condition_error').fsBanner({
		                content: I18n.t('js_translations.business_calendar.no_cond_warning'),
		                canClose: false,
		                type: 'error',
		                multiple: false
		              });
              		jQuery('#sla_filter_component_btn').focus();
					return false;
				}
				if(!jQuery('#sla_filter_component').conditionFilter('validate')) {
					return false;
				}
			}
			if(no_condition && !is_default && !bhErmEnabled) {
				//Hack for hideThese() function in jquery.validate.js version 1.13 which removes the text from the container.
				var _errorLabel = $('label[for=sla_policy_conditions]');
				_errorLabel.text(_errorLabel.data("errorText")).addClass('error').show();
				$('.add_new_condition .dropdown-toggle').qtip('hide');
			}
			else {
				removeLevel();
				reconstruct();
				if(bhErmEnabled)
				{
					var tempCond = readFilterComponentConditions();
					var matchType = jQuery('#condition_choicelist :checked').val();
					var len = tempCond.length;
					// change filter-comp format to db format
					for(var i = 0; i<len; i++){
						var data = tempCond[i]['parent_name'];
						delete tempCond[i]['parent_name'];
						tempCond[i]['evaluate_on'] = data;
					}
					var conditionsData = {};
					conditionsData[matchType] = tempCond;
					jQuery("#helpdesk_sla_policy_conditions").val(ItilUtil.jsonStringifyWrapper(conditionsData));
				}
				form.submit();
			}
		}
		removeLevel = function() {
			$('tr.escalations:visible').each(function(){
				if($.trim($(this).find('input.attendees-email').val()) == "" && $(this).is(':visible')) {
					var table = $(this).parents('table');
					$(this).hide();
					change_levels($(this), $(this).parents('table').data('max-level'), true);
					table.find('.add_next_level .level').html(table.data('max-level') - table.find('tr.escalations:hidden').length + 1);
				}
			});

		}
  	reconstruct = function() {
  		var visible_levels = $('[rel=reconstruct]:visible');
  		if(visible_levels.length) {
				visible_levels.each(function() {
					var type = $(this).data('type');
					var level = $(this).data('level')
					var name = "helpdesk_sla_policy[escalations][" + type + "][" +
								level + "]";

					var parent = this;
					$(this).find('input.attendees-email, select').each(function() {
						if($(this).hasClass('select2-input'))
							return this;
						if($(this).data('name') === 'email_to') {
							var input_element = $(this);
							var attendees = $(this).select2('data');
							var list = {'agents_id':[], 'ag_list':[] };
							for(var k = 0; k < attendees.length; k++){
								var key = attendees[k].type === "ag_list" ? attendees[k].type : "agents_id"
								list[key].push(attendees[k].id);}
							 var value = list;
							if(value !== "" ) {
								$.each(value, function(index, value) {
									$(parent).append($('<input>').attr({type: 'hidden',
																		name: name + `[${index}][]`, value: value}));									
								});
							}
						}
						else {
							this.name =  name + "[" + $(this).data('name') + "]";
						}
					});
				});
			}
			else {
				$('form.sla_policy_form').append($('<input>').attr({type: 'hidden',
					name: 'helpdesk_sla_policy[escalations][response]', value: ""}));
				$('form.sla_policy_form').append($('<input>').attr({type: 'hidden',
					name: 'helpdesk_sla_policy[escalations][resolution]', value: ""}));
			}

			return true;
  	}
  	$('.sla_policy_form #sub_condition_div .delete_conditions,.sla_policy_form #sub_sub_condition_div .delete_conditions').off('click');

  	 $('.sla_policy_form #ticket_type .delete_conditions:not(:eq(0))').on('click',function(){
  	 	$('#s2id_sub_condition_select').removeClass('disabled');
  	 	var div_to_remove=$(this).parent();
  	 	div_to_remove.find('.select2-search-choice-close').trigger('click');
  	 	div_to_remove.find('.condition').hide();
  	 	$('#add_new_sub_cond').show();
  	 	if(div_to_remove.attr('id')=='sub_sub_condition_div'){
  	 		$('#ticket_type .condition:eq(1)').hide();
  	 		div_to_remove.hide();
  	 		$('#or_div').hide();
  	 		var selected=$("#sub_condition_select :selected").val();
		    if(selected==1){
		      $('#add_new_sub_cond ul li:eq(1)').show();
		    }
		    else if(selected ==2){
		      $('#add_new_sub_cond ul li:eq(0)').show();
		    }
  	 	}
  	 	else{
  	 		if($('#sub_sub_condition_div').is(":visible")){
  	 			var selected=$("#sub_sub_condition_select :selected").val();
			   	$('#sub_condition_select').select2("val",selected);
			   	if(selected ==1){
			   		jQuery('#requested_parent_catalog_item').detach().appendTo('#sub_condition_div').show();
			   		$('#add_new_sub_cond ul li:eq(1)').show();
			   	}
			   	else if(selected==2){
			   		jQuery('#requested_parent_catalog_category').detach().appendTo('#sub_condition_div').show();
			   		$('#add_new_sub_cond ul li:eq(0)').show();
			   	}
			   	$('#sub_sub_condition_div,#or_div').hide();
  	 		}
  	 		else{
  	 			div_to_remove.hide();
		   		$('#trigger_sub_condition').removeClass("disabled");
		   		$('#sub_sub_condition_select,#sub_condition_select').select2("val","0");
	    		$('#sub_condition_div,#sub_arrow_div,#add_new_sub_cond').hide();
	    		$('#s2id_sub_condition_select,#s2id_sub_sub_condition_select').removeClass('disabled');
  	 		}
  	 	}
  	 });

  	function assign_dropdown_values(index, value){
    	if(index==0)
            jQuery('#sub_condition_select').select2("val",value);
          else{
            jQuery('#sub_sub_condition_select').select2("val", value);
            jQuery('#add_new_sub_cond li a:eq(0)').trigger('click');
          }
    }

  	setTimeout(function(){
      var sub_conditions=jQuery('#sub_condition_div .condition:not(".hide")');  
      var value = $("#helpdesk_sla_policy_conditions_ticket_type").val() || '';
      var hasSrType = !_.isEmpty(_.intersection(value, window.srTypes));
	  if(value && hasSrType)
      {
        jQuery("#trigger_sub_condition").removeClass('disabled');
        if(sub_conditions.length==0)
          	jQuery('#add_new_sub_cond,#sub_condition_div,#sub_arrow_div,#sub_sub_condition_div,#or_div').hide();
        else
          jQuery("#trigger_sub_condition").trigger('click');
      }
      else
        jQuery('#sub_condition_div,#sub_arrow_div,#sub_sub_condition_div,#or_div,#add_new_sub_cond').hide();

      jQuery.each(sub_conditions,function(index,a){
        if(a.id == 'requested_parent_catalog_category')
        	assign_dropdown_values(index,2);
        else
          	assign_dropdown_values(index,1);
      });
      if(sub_conditions.length==1){
        jQuery('#sub_sub_condition_div,#or_div').hide();
        jQuery('#add_new_sub_cond').show();
        if(jQuery('#sub_condition_select :selected').val() == 1)
          jQuery('#add_new_sub_cond ul li:eq(0)').hide();
        else
          jQuery('#add_new_sub_cond ul li:eq(1)').hide();
      }
      else if(sub_conditions.length==2)
        jQuery('#add_new_sub_cond ul li').hide();

      condition_box_resize();
    },10);
	});

	// sla-filter-component functions start
	var permittedConditions;
	var savedCond = [];
	var slaMetaData = {};
	var isSlaEditPage;
	var isClonePage;
	fetchAndRenderSlaFilterComponent = function (){
		if(Object.keys(savedCond)[0] === 'all' || !isSlaEditPage){
			jQuery("#all_radio").attr('checked', 'checked');
		} else{
			jQuery("#any_radio").attr('checked', 'checked');
		}
		privateApiAjax({
			type: 'GET',
			url: '/ws/'+current_workspace_id+'/admin/sla_policies/filter_component_source_data',
			data: { modules: ["ticket"], type: 'sla_filter', item_workspace_id: current_workspace_id },
			success: function(receivedData) {
				permittedConditions = receivedData;
				renderSlaFilterComponent(permittedConditions, savedCond[Object.keys(savedCond)[0]]);
			}
		});
	};

	setSavedCond = function (cond, meta_data, editPage, is_clone){
		isSlaEditPage = editPage;
		if (cond.hasOwnProperty('all') || cond.hasOwnProperty('any')){
			var tempCond = cond[Object.keys(cond)[0]];
			var len = tempCond.length;
			for(var i = 0; i<len; i++){
				var data = tempCond[i]['evaluate_on'];
				delete tempCond[i]['evaluate_on'];
				tempCond[i]['parent_name'] = data;
			}
		}
		savedCond = cond;
		slaMetaData = meta_data;
		isClonePage = is_clone;
	};

  renderSlaFilterComponent = function (permittedConditions, savedCond){
    var lookupFields = _.find(permittedConditions, function(obj){ return obj.name == 'ticket'}).lookup_fields || {};
    slaMetaData.lookupFields = lookupFields;
    slaMetaData.current_workspace_id = current_workspace_id;
    
    // Use strategy configuration for filter component
    var filterContext = {
        current_workspace_id: current_workspace_id
    };
    
    strategyUtils.requireStrategy('sla_filter_config', function(filterConfig) {
        
        var allSearchableFields = filterConfig.searchable_fields.concat(Object.keys(lookupFields));
        
        jQuery('#sla_filter_component').conditionFilter({
            'ignore_field_types': ['subject'],
            'fieldsJSON': permittedConditions,
            'no_value_ops_list': ['is_empty', 'is_not_empty', 'is_any_value'],
            'add_new_label': I18n.t('js_translations.business_rules.add_condition'),
            'ops_list' : {
                'text': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with", "is_empty", "is_not_empty"],
                'paragraph': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with"],
                'choicelist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
                'nestedlist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty', 'is_any_value'],
                'numeric': ["is", "is_not", "greater_than", "less_than", "greater_than_or_eql", "less_than_or_eql", "is_empty", "is_not_empty"],
                'date': ["is_in_the_range"],
                'checkbox': ['is'],
                'multiselect_choicelist': ['includes', 'does_not_include', 'is_empty', 'is_not_empty'],
                'custom_operator_list': ['includes'],
                'ws_operator_list': ['includes', 'does_not_include']
            },
            'set_data': savedCond,
            "searchable_fields": allSearchableFields,
            'search_urls': filterConfig.search_urls,
            'constructOptionsWithModuleInfo': filterConfig.constructOptionsWithModuleInfo,
            'getModuleStatusAndName': filterConfig.getModuleStatusAndName,
            'generateCustomLabelForSavedConditions': filterConfig.generateCustomLabelForSavedConditions,
            'isMspModule': filterConfig.isMspModule,
            'showFullTextForSelectedPill': filterConfig.showFullTextForSelectedPill,
            'globalWorkspaceId': globalWorkspaceId,
            'removeIdsSuffix': true,
            'allowEmptyRhs': filterConfig.allowEmptyRhs,
            'meta_data': slaMetaData || {}
        });
    }, filterContext);
	};

	readFilterComponentConditions = function (){
		var conditionData = jQuery('#sla_filter_component').conditionFilter({
			'get_data': true,
			'fieldsJSON': permittedConditions,
			'get_field_type': true
		});
		return conditionData;
	};

	// sla-filter-component functions end

	//SLA policy Service Catalog Starts
	$(".sla_policy_form #helpdesk_sla_policy_conditions_ticket_type").on('change',function(){
		var value = $(this).val();
		var hasSrType = !_.isEmpty(_.intersection(value, window.srTypes));
	    if(value && hasSrType)
	      $("#trigger_sub_condition").removeClass('disabled');
	    else
	      $("#trigger_sub_condition").addClass('disabled');
	  });

	  $(".sla_policy_form #trigger_sub_condition").on("click", function(){
	    $(this).addClass("disabled");
	    $('#sub_condition_div,#sub_arrow_div').show();
	    $('#add_new_sub_cond').hide();
	    condition_box_resize();
	  });

	  function sla_ticket_type_service_catalog_show_hide(cond_1,cond_2,option_1,option_2)
	  {
	  	cond_1.hide();
	  	cond_2.detach().appendTo('#sub_condition_div').show();
	  	option_1.hide();
	  	option_2.show();
	  }

	  $(".sla_policy_form #sub_condition_select").on('change',function(){
	    var selected=$(this).find(':selected').val();
	    var add_new_sub_condition=$('#add_new_sub_cond');
	    var condition_1= $("#requested_parent_catalog_category");
	    var condition_2 = $("#requested_parent_catalog_item");
	    var dropdown_option_1 =$("#add_new_sub_cond ul li:eq(0)");
	    var dropdown_option_2 = $("#add_new_sub_cond ul li:eq(1)");
	    add_new_sub_condition.show();
	    $('#sub_condition_div .condition .select2-search-choice-close').trigger('click');
	    if(selected ==1)
	    	sla_ticket_type_service_catalog_show_hide(condition_1,condition_2,dropdown_option_1,dropdown_option_2);
	    else if(selected == 2)
	    	sla_ticket_type_service_catalog_show_hide(condition_2,condition_1,dropdown_option_2,dropdown_option_1);
	    else{
	      condition_1.hide();
	      condition_2.hide();
	      add_new_sub_condition.hide();
	    }
	  });

	  $('.sla_policy_form #add_new_sub_cond li').on('click',function(ev){
	    ev.preventDefault();
	    $('#s2id_sub_condition_select').addClass('disabled');
	    $('#add_new_sub_cond').hide();
	    $(this).hide();
	    $('#sub_sub_condition_div,#or_div').show();
	    var selected=$("#sub_condition_select :selected").val();
	    if(selected==1){
	      $('#sub_sub_condition_select').select2("val","2");
	      $('#requested_parent_catalog_category').detach().appendTo('#sub_sub_condition_div').show();
	    }
	    else if(selected == 2)
	    {
	      $('#sub_sub_condition_select').select2("val","1");
	      $('#requested_parent_catalog_item').detach().appendTo('#sub_sub_condition_div').show();
	    }
	    $('#s2id_sub_sub_condition_select').addClass('disabled');
	  });

	  $('.sla_policy_form #helpdesk_sla_policy_conditions_ticket_type').on('change',function(event){
	  	var value = $(this).val();
	  	var hasSrType = !_.isEmpty(_.intersection(value, window.srTypes));
	    if(!value || hasSrType)
	    {
	      $('#trigger_sub_condition').addClass("disabled");
	      $('#sub_sub_condition_select,#sub_condition_select').select2("val","0").trigger('change');
	      $('#s2id_sub_condition_select,#s2id_sub_sub_condition_select').removeClass('disabled');
	      $('#sub_sub_condition_div .condition .select2-search-choice-close').trigger('click');
	      $('#sub_condition_div,#sub_arrow_div,#sub_sub_condition_div,#or_div,#add_new_sub_cond,#requested_parent_catalog_item,#requested_parent_catalog_category').hide();
	    }
	    if($('#sub_arrow_div').is(':visible'))
	    	$('#trigger_sub_condition').addClass("disabled");
	    else
	    {
	    	var condition_selector=jQuery('#ticket_type .condition_autocompleter ul.select2-choices:eq(0)');
	    	if(value && event.added && window.isRequestType(event.added.text))
	    	{
	    		$('#trigger_sub_condition').qtip('toggle', true);
          		setTimeout(function(){$('#trigger_sub_condition').qtip('toggle', false);},3000);
	    	}
	    }
	  });
	  $('.sla_policy_form').on('submit',function(){
	    var conditions=$('#ticket_type .condition:visible');
	    conditions.each(function(index,item){
	      var is_empty=$(item).find("ul li.select2-search-choice").length;
	      if(is_empty==0){
	        $(item).parent().find('.delete_conditions').trigger('click');
	      }
	    });
	    if($('.sla_policy_form').valid() && !$("#category:visible").length) {
			$("#category").remove();
	    }
	  });
	  function condition_box_resize(){
	    var copy_width=$('#ticket_type .condition_autocompleter').width();
	    var margin_val = $('html').attr('dir')=="ltr"? "margin-left" : "margin-right"
	    copy_width=copy_width-138;
	    $('#ticket_type .condition').css("width",copy_width);
		$('#or_div').css(margin_val, copy_width+247);
	  }
	  $(window).on('resize', function() {
	    condition_box_resize();
	  });
	// SLA policy Service Catalog Ends
})(jQuery);
function selectAgentOptions(select_element, choices, email_options) {
    function reqOptions(state) {
        if (state.sep) {
            return '<span class="muted">' + state.text + '</span>'
        }
        if (!state.id) {
            return '<span class="cursor-default">' + state.text + '</span>'
        } else {
            return escapeHtml(state.name);
        }
    }
    
    // Use strategy configuration for agent selection
    strategyUtils.requireStrategy('agent_selection_config', function(agentConfig) {        
        select_element.select2({
            closeOnSelect: false,
            multiple: true,
            allowClear: true,
            ajax: {
                type: 'get',
                url: "/search/autocomplete/agents_and_agent_groups",
                dataType: 'json',
                contentType: "json",
                contentType: 'application/json',
                data: function (term) {
                    var queryParams = {q: term}
                    if(agentConfig.includeWorkspaceId) {
                        queryParams.workspace_id = current_workspace_id;
                    }
                    return queryParams
                },
                results: function (data) {
                    _.filter(choices, function (item) {
                        data.push({
                            'id': item[0].toString(),
                            'name': item[1]
                        });
                    });
                    data.push({
                        'sep': true,
                        'text': currentWorkspace.template_type === 'global' ? I18n.t('js_translations.autocomplete_text').split(',')[0] : I18n.t('js_translations.autocomplete_text')
                    });
                    return {
                        results: data
                    };
                }

            },
            initSelection: function (element, callback) {
                var options = [];
                if (typeof (email_options) === "object") {
                    var data = email_options || [];
                    // data - keys: agents_id, ag_list
                    Object.keys(data).forEach(function (value) {
                        var email_data = data[value].toString().split(",");
                        email_data && _.filter(choices, function (item) {
                            if (email_data.indexOf(item[0].toString()) != -1) {
                                options.push({
                                    'id': value == "ag_list" ? item[0] : item[0].toString(),
                                    'name': item[1],
                                    'type': value
                                });
                            }
                        });
                    });
                }
                if (options != null) {
                    callback(options);
                }
            },
            formatResult: reqOptions,
            formatSelection: reqOptions
        }).select2('val', []);
    });
}
