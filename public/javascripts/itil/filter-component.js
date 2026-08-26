/*
Condition Filter Plugin
https://confluence.freshworks.com/display/FRES/Condition+Filter+Component

Usage: 
	$('#elmentid').conditionFilter({
	    'ignore_field_types': ['default_requester'], 	// optional (array) : any type of fields to be ignored inside given data
	    'fieldsJSON': JSON_DATA, 						// required (json)  : all fields JSON data
	    'set_data': criteria_data || [], 				// optional (array) : for populating saved filters
	    'unique_selection': false					// optional (boolean) : allow to select a field only once if true
	});

Get data from filters: 
	$('#elmentid').conditionFilter({'get_data': true, 'fieldsJSON': JSON_DATA }); // returns an array of conditions

Validate filters:
	$('#elmentid').conditionFilter('validate'); // returns boolean

Usage: When you want multilevel dropdown for value selection
    - pass hasMultiLevelValArray as true
    - fieldJson with structure 
      fieldJson = {
        choices: {
          choices: [
            {
              label: 'Category1'
              choices: {
                'fieldName1': 'Field Label 1',
                'fieldName2': 'Field Label 2'
              }
            },
            {
              label: 'Categroy 2'
              choices: {
                'fieldName3': 'Field Label 3',
              }
            }
          ]
        }
      }

      jQuery('element_id').conditionFilter({
          'fieldsJSON': fieldJson,
          'set_data': [],
          'hasMultiLevelValArray': true
      });

*/
(function ($){
    $.fn.conditionFilter = function( settings ) {
    	var options = {
    	 	container : $(this),
    	 	add_btn_id : $(this).attr('id') + '_btn',
			add_new_label: false,
    	 	fieldsJSON : [],
    	 	disable_default_input: '',
			get_data: false,
			captureAutocompleteText:false,
    	 	set_data : [],
    	 	meta_data: [], // contains searchable fields meta data
			date_placeholders: [],
    	 	ignore_field_types: [],
    	 	get_column_name: false, // If true, include field column_name in 'get_data'
    	 	get_workspace_id: false,
    	 	unique_selection: false,
			handle_unique_selection_btn: false,
    	 	type_list : ['name', 'operator', 'value', ''],
			nestedLocations:[],
			validateDeletedFields:[],
      		show_empty_row: false, // always show one empty row
			avoid_empty_row_focus: true, // avoid empty row focus on init
      		multilevel_nested_field: false,
			multiSelectOps_list: ['includes','does_not_include','includes_any'],
			no_value_ops_list: ['no_value', 'is_not_empty', 'is_empty', 'is_any_value'], // contains list of 'no_value' operator types like is_empty, is_not_empty
            text_placeholder: false,
			tags_operators: ['any_of', 'none_of'],
			// Value-only mode options for streamlined interfaces
			hide_field_name: false,
			hide_operator: false,
			hide_add_row: false,
			hide_delete_row: false,
			default_field: null,
			default_operator: null,
			value_only_mode: false,
			// Excluded filters when one from list is selected
			excluded_filters_when_one_from_list_selected: [],
    	 	ops_list : {
    	 		'text': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with"],
    	 		'paragraph': ["is", "is_not", "contains", "does_not_contain", "starts_with", "ends_with"],
    	 		'choicelist': ['is', 'is_not'],
				'multiselect_choicelist': ['is', 'is_not', 'includes', 'does_not_include', 'is_empty', 'is_not_empty'],
				'text_with_list': ["is", "is_not", "contains", "does_not_contain", "any_of", "none_of", "starts_with", "ends_with", "includes_any", "does_not_include"],
				'no_value': [], // name and operator only - without value
				'no_operator': [], // name and value only - without operator
					'no_operator_multiselect': [], // name and value only - without operator, multiselect values
				'from_operator_dropdown': ['from'],
				'for_operator_dropdown':['for'],
    	 		'checkbox': ['is'],
    	 		'nestedlist': ['is'],
    	 		'numeric': ["is", "is_not", "greater_than", "less_than"],
				'date': ["between"],
				'multi_tags': ["includes_any", "does_not_include"]
    	 	},
    	 	ops_text: {
    	 		"is": translateText('operators.is'),
    	 		"is_not": translateText('operators.is_not'),
				"is_empty": translateText('operators.is_empty'),
				"is_not_empty": translateText('operators.is_not_empty'),
				'is_any_value': translateText('operators.is_any_value'),
				"includes": translateText('operators.includes'),
				"does_not_include": translateText('operators.does_not_include'),
    	 		"contains": translateText('operators.contains'),
    	 		"does_not_contain": translateText('operators.does_not_contain'),
    	 		"starts_with": translateText('operators.starts_with'),
    	 		"ends_with": translateText('operators.ends_with'),
    	 		"greater_than": translateText('operators.greater_than'),
				"greater_than_or_eql": translateText('operators.greater_than_or_eql'),
    	 		"less_than": translateText('operators.less_than'),
				"less_than_or_eql": translateText('operators.less_than_or_eql'),
                "between": translateText('operators.between'),
                "is_in_the_range": translateText('operators.between'),
                "includes_any": translateText('operators.includes_any'),
                "belongs_to": translateText('operators.belongs_to'),
				"any_of": translateText('operators.any_of'),
				"none_of": translateText('operators.none_of'),
				"from": translateText('operators.from'),
				"for": translateText('operators.for'),
				"relative_values": translateText('operators.relative_values'),
				"dynamic_values": translateText('operators.dynamic_values'),
				"exactly_ago": translateText('operators.exactly_ago'),
				"exactly_away": translateText('operators.exactly_away'),
				"atleast_ago": translateText('operators.atleast_ago'),
				"atleast_away": translateText('operators.atleast_away'),
				"not_exactly_ago": translateText('operators.not_exactly_ago'),
				"not_exactly_away": translateText('operators.not_exactly_away'),
				"not_atleast_ago": translateText('operators.not_atleast_ago'),
				"not_atleast_away": translateText('operators.not_atleast_away')
    	 	},
    	 	placeholders: {
    	 		'default': translateText('placeholders.default'),
    	 		'text': translateText('placeholders.text'),
    	 		'paragraph': translateText('placeholders.text'),
    	 		'numeric': translateText('placeholders.numeric'),
				'decimal': translateText('placeholders.decimal'),
                'date': translateText('placeholders.days_count'),
    	 		'not_found': translateText('placeholders.not_found'),
    	 		'incomplete_field': translateText('placeholders.incomplete_field'),
    	 		'invalid_filter': translateText('placeholders.invalid_filter'),
    	 		'search': translateText('placeholders.search'),
    	 		'type_and_search': translateText('placeholders.type_and_search'),
    	 		'searching': translateText('placeholders.searching'),
    	 		'add_condition': translateText('placeholders.add_condition'),
                'add_new_sub_condition': translateText('placeholders.add_new_sub_condition'),
                'condition_all': translateText('placeholders.condition_all'),
                'condition_any': translateText('placeholders.condition_any'),
                'sub_condition_match_instruction':  translateText('placeholders.sub_condition_match_instruction'),
    	 		'selected': translateText('placeholders.selected'),
    	 		'not_selected': translateText('placeholders.not_selected'),
				'no_datefields': translateText('placeholders.no_datefields')
    	 	},
			searchable_fields: ['agent', 'owner_id', 'department', 'department_id', 'asset', 'config_items'],
			search_urls: {
							'agent' : '/search/autocomplete/agents?q=',
							'owner_id' : '/search/autocomplete/agents?q=',
							'department' : '/search/autocomplete/departments?q=',
							'department_id' : '/search/autocomplete/departments?q=',
							'asset': '/cmdb/items/itil_dialog_search.json?sSearch=',
							'config_items': '/cmdb/items/itil_dialog_search.json?sSearch=',
							'requester_id': '/search/autocomplete/requesters?q=',
							'impacted_service_ids': '/cmdb/items/itil_dialog_search.json?ci_type=' + settings.services_ci_type + '&sSearch='
						},
			lookup_fields: ['custom_lookup_bigint', 'custom_multi_lookup', 'custom_lookup']
        };
		// Utility: Replace keys in options.placeholders with values from settings.placeholders if present
		if (settings && settings.placeholders) {
			settings.placeholders = $.extend(options.placeholders, settings.placeholders);
		}

        if (settings !== 'validate'){
            options = $.extend(options, settings)
        }

        var container = options.container,
						keys = ItilUtil.KEYS;

        generateDomTypeFields(options.fieldsJSON);

        if(options.multilevel_nested_field){
        	var mapper =  nestedMapperForMutlilevel(),
        		id_value_mapper = mapper.id_val,
        		value_id_mapper = mapper.val_id,
        		parent_field_mapper = mapper.parent_val;
        }

        if(settings == 'validate'){
        	return validateFilters();
        }
        else if(settings.get_data){
        	return getFiltersData(options, settings);
        }
        else if(options.set_data.length){
        	setSavedData(options.set_data);
        	
        	// Apply value-only mode hiding after setData immediately
        	if (options.value_only_mode) {
        		enforceValueOnlyModeHiding();
        	}
        }
        else{
        	init();
        }
		container.trigger('cf.init', options);
    	function init(){
			var tooltipTitle = 'title="'+ I18n.t("js_translations.max_limit_conditions", {maxLimit: options.maxLimit}) +'"',
				maxLimitReached = options.set_data.length && options.maxLimit === options.set_data.length;

    		var wrapper = '<div class="filter-list filter-component mb20"></div>'
							+'<a id="'+options.add_btn_id+'" href="javascript:void(0)" '+ (maxLimitReached ? tooltipTitle : '') + ' class="add-filter-row tooltip'+ (maxLimitReached ? ' disable-add-button': '') + (options.hide_add_row ? ' hidden' : '') + '">'
    						+'<i class="rounded-add-icon mr10"></i>'
                            +(options.add_new_label ? options.add_new_label : options.placeholders.add_condition)
                            +'</a>';

    		container.html(wrapper);
    		container.off('.conditionFilter');

    		// Mark container as value-only mode for external scripts
    		if (options.value_only_mode) {
    			container.attr('data-value-only-mode', 'true');
    		}

    		attachEvents();

    		// Handle value-only mode initialization
    		if (options.value_only_mode) {
    			if (options.default_field && options.default_operator && options.set_data.length === 0) {
    				initializeValueOnlyMode();
    			} else {
    				// Force hiding immediately without delay
    				enforceValueOnlyModeHiding();
    			}
    		}

    		if(options.show_empty_row && options.set_data.length === 0 && !options.value_only_mode){
    			container.find('#'+options.add_btn_id).trigger('click');
    		}
    	}


    	function generateDomTypeFields(allfields){
			var fields = [];

	        function assignDomType(field_obj){
				switch (field_obj.field_type) {
					case 'default_department_head':
                    case 'default_change_department_head':
					case 'default_vip_user':
					case 'custom_checkbox':
					case 'default_ticket_workspace_head':
                        field_obj.field_type = 'custom_checkbox';
                        field_obj.dom_type = 'checkbox';
                        field_obj.choices = { 'selected': options.placeholders.selected, 'not_selected': options.placeholders.not_selected };
                        break;

                    case 'nested_field':
                    case 'default_category':
                        field_obj.dom_type = 'nestedlist';
                        break;

                    case 'default_subject':
                    case 'custom_text':
                    case 'default_first_name':
                    case 'default_last_name':
                    case 'default_job_title':
                    case 'default_email':
                    case 'default_phone':
                    case 'default_mobile':
                    case 'custom_url':
                    case 'custom_phone_number':
                        field_obj.dom_type = 'text';
                        break;

                    case 'default_description':
                    case 'custom_paragraph':
                    case 'default_address':
                        field_obj.dom_type = 'paragraph';
                        break;

                    case 'custom_number':
                    case 'custom_decimal':
					case 'cost':
					case 'delivery_time':
					case 'quantity':
                        field_obj.dom_type = 'numeric';
                        break;

                    case 'default_planned_start_date':
                    case 'default_planned_end_date':
                    case 'custom_date':
                        field_obj.dom_type = 'date';
                        field_obj.date_range = true;
                        field_obj.choices = {
							"select_date": translateText('placeholders.select_date'),
							"date_range": translateText('placeholders.select_time_period'),
							"select_from_placeholder": translateText('placeholders.select_from_placeholder')
						};
                        break;

					case 'admin_role':
					field_obj.dom_type = 'admin_role';
					break;

					case 'multiselect_choicelist':
					case 'custom_multi_select_dropdown':
					case 'custom_multi_lookup':	
					field_obj.dom_type = 'multiselect_choicelist';
					break;
					case 'multiselect_choicelist_not_empty':
						field_obj.dom_type = 'multiselect_choicelist_not_empty';
						break;
					case 'multi_tags':
						field_obj.dom_type = 'multi_tags';
					break;
					case 'text_with_list':
						field_obj.dom_type = 'text_with_list';
					break;
					case 'belongs_to':
					field_obj.dom_type = 'belongs_to';
					break;
					case 'no_operator':
					field_obj.dom_type = 'no_operator';
					break;
					case 'no_operator_multiselect':
						field_obj.dom_type = 'no_operator_multiselect';
						break;
					case 'no_value':
						field_obj.dom_type = 'no_value';
						break;
					case 'from_operator_dropdown':
					field_obj.dom_type = 'from_operator_dropdown';
					break;
					case 'for_operator_dropdown':
					field_obj.dom_type = 'for_operator_dropdown';
					break;
                    case 'custom_operator_list':
                        field_obj.dom_type = 'custom_operator_list';
                        break;
                    case 'ws_operator_list':
                        field_obj.dom_type = 'ws_operator_list';
                        break;
                    default:
                        field_obj.dom_type = 'choicelist';
                }
                return field_obj;
	        }

        $.each(allfields, function(){
            if(this.multilevel){ // multilevel data
                $.each(this.choices, function(){
                    assignDomType(this);
                    if (this.subconditions){ // subconditions data
                        for(var subcondition in this.subconditions){
                            generateDomTypeFields([this.subconditions[subcondition]]);
                        }
                    }
                });

		        if(this.choices.length){
		        	fields.push(this);
		        }
		    }
	        else{ // cheking ignore_field_types for single level obj only
	        	if(options.ignore_field_types.length == 0 || (options.ignore_field_types.length && options.ignore_field_types.indexOf(this.field_type) == -1)){
	        		assignDomType(this);
	        		fields.push(this);
	        	}
	        }	  
        });

        options.fieldsJSON = fields;
      }

		function createRow(subcondition, isFirst){
            var row = '',
                filterInput = '<div class="filter-input">'
                        +'<input class="filter-autosuggest" tabindex="0" type="text" placeholder="' + options.placeholders.default + '">'
                        +'<div class="filter-dropdown">'
                            +'<ul></ul>'
                        +'</div>'
                    +'</div>';
            
            if (subcondition) {
                var subconditionTypeSelector = '';
                if (isFirst) {
                    var conditionAllText = (options.condition_all_label ? options.condition_all_label : options.placeholders.condition_all),
                        conditionAnyText = (options.condition_any_label ? options.condition_any_label : options.placeholders.condition_any),
                        instructionText = (options.sub_condition_match_instruction ? options.sub_condition_match_instruction : options.placeholders.sub_condition_match_instruction);

                    subconditionTypeSelector += '<div class="toggle-button-labelled-container">'
                        +'<div class="toggle-button-labelled">'
                            +'<input type="checkbox" class="checkbox">'
                            +'<div class="knob-container">'
                                +'<div class="knob">'+ conditionAllText +'</div>'
                                +'<div class="knob">'+ conditionAnyText +'</div>'
                            +'</div>'
                        +'</div>'
                        +'<span class="instruction">'+ instructionText +'</span>'
                    +'</div>'
                }


                row += subconditionTypeSelector +'<div class="filter-row clearfix">'
                    +'<span class="rounded-minus-icon remove-filter-row pull-left for-subcondition"></span>'
                    +'<div class="filter pull-left" data-has-subcondition="true">'
                        + filterInput
                    +'</div>'
                +'</div>';
            } else {
                row += '<div class="filter-row clearfix">'
                    +'<span class="rounded-minus-icon remove-filter-row pull-left' + (options.hide_delete_row ? ' hidden' : '') + '"></span>'
                    +"<div class='filter pull-left'>"
                        + filterInput
                    +'</div>'
                +'</div>';
            }

            return row;
		}

		function searchPlaceholder(li) {
			return li += '<p class="nope">'+options.placeholders.type_and_search+'</p>';
		}

		function staticChoices(filter, field_obj) {
			var selected_choices = [],
				hasMultiselectSupport = isMultiselectOperator(filter),
				li = '';
			
			if(hasMultiselectSupport && filter_selected.length >= 3){
				selected_choices = getSelectedChoices(filter);
			}

			$.each(field_obj.choices, function(key, value){
				if(key == 'choices'){ // multilevel data
					$.each(value, function(key1, value1){
						li += '<li name="'+this.name+'" multilevel>'+DOMPurify.sanitize(this.label)+'<i class="ficon-arrow-right ml8 pull-right"></i></li>';
					});
				}
				else{
					if(hasMultiselectSupport && (selected_choices.length == 0 || selected_choices.indexOf((value.id || key)) == -1)){
						li += '<li name="'+(value.id || key)+'">'+(value.name || value)+'</li>';
					}
					else if(!hasMultiselectSupport){
						li += '<li name="'+key+'">'+value+'</li>';
					}
				}
			});
			return li;
		}

		function createMultilevelInput(li, event, options, edit_item) {
			event.stopPropagation();
			var list = '',
				filter = li.closest('.filter'),
				input = filter.find('input.filter-autosuggest'),
				type_list = options.type_list,
				filter_selected = filter.find('> .filter-selected'),
				type = type_list[filter_selected.length],
				selected_operator_val = filter_selected.eq(1).attr('value'),
				multilevel_key = 'enter_input',
				val = '',
				multilevel_data = getMultilevelData(filter_selected, filter),
				inputType, filter_dropdown_value;

				if(edit_item.length && !edit_item.attr('multilevel_key')) {
					val = edit_item.find('input[name="value"]').val().trim();
				}

				filter.addClass('active');
				filter.find('.filter-dropdown .nope').remove();

				if(filter.find('.filter-selected.hide').length){
					type = filter.find('.filter-selected.hide').attr('data-type');
				}
				var fields_data = _.find(multilevel_data.field_obj.choices.choices, function(obj){ return obj.name == multilevel_key });
				if(fields_data.type === 'TEXT' || options.text_placeholder) {
					inputType = 'text';
				} else if(fields_data.type === 'PARAGRAPH') {
					inputType = 'paragraph';
				} else {
					inputType = 'number';
				}

				list += '<li class="multilevel-nav"><i class="ficon-arrow-left mr8"></i>'+fields_data.label+'</li>'; // Multilevel Back Action
				if(inputType === 'paragraph') {
					list += '<textarea name="custom-input" multilevel_key="'+multilevel_key+'" class="filter-pill-input insert-placeholder-target required" >'+val.replace(/"/g,'')+'</textarea>';
				} else {
					list += '<input name="custom-input" multilevel_key="'+multilevel_key+'" type="'+ inputType +'" value="'+ val.replace(/"/g,'') +'" class="filter-pill-input insert-placeholder-target required" />';
				}
                if (options.text_placeholder){
                    list += '<a class= "l_placeholder">'+translate("insert_placeholder")+'</a>';
                }
                list += '<div class="pill-submit"><button class="btn btn-primary" type="button">'+translateText('submit')+'</button></div>';

			    input.parent().removeClass('prevent');
	    		filter.find('.filter-dropdown').show()
		            .css({ 'top': input.position().top + input.height(), 
		                    'left': input.position().left })
		    		.find('ul').addClass('custom-input-filter').attr('data-type', type).html(list);
	    	
	    		filter.find('.filter-dropdown li').eq(0).addClass('hover');

				ItilUtil.handleEllipsis('#'+options.container.attr('id'));
				if(inputType === 'paragraph') {
					filter_dropdown_value = filter.find('.filter-dropdown textarea');
				} else {
					filter_dropdown_value = filter.find('.filter-dropdown input');
				}
				if(filter_dropdown_value.length > 0) {
					filter_dropdown_value.focus();
					return;
				}
		}
		function showFullTextForValue(){
			var  valueEllipsisElements= jQuery('#'+options.container.attr('id')).find('[data-type="value"] [data-ellipsis=true]');
			var ele;
			valueEllipsisElements.each(function() {
				if(jQuery(this).is(':visible')) {
					ele = jQuery(this)[0];
					jQuery(ele).addClass('show-full-text').removeAttr('data-original-title');
				}
			})
		}
		function createItem(create_obj){ // ('Priority', 'priority', 'name')
			var input = '',
                label = create_obj.label, 
                name = create_obj.name, 
                type = create_obj.type,
                dom_type = create_obj.dom_type, 
                multilevel_key = create_obj.multilevel_key, 
                isMultiselectValue = create_obj.isMultiselectValue, 
                rowData = create_obj.rowData, 
                relative_value = create_obj.relative_value,
				multilevel_key = multilevel_key ? ('multilevel_key="'+multilevel_key+'"') : '',
				dom_type_list = ['text', 'paragraph', 'numeric', 'multi_tags'],
				item_id = rowData && rowData.item_id ? ('item_id="'+rowData.item_id+'"') : '',
				field_id = rowData && rowData.field_id ? ('field_id="'+rowData.field_id+'"') : '',
				dom_type_class = (dom_type && (dom_type_list.indexOf(dom_type) != -1)) ? ('filter-dom filter-' + dom_type) : '',
				text_field_class = (rowData && rowData.field_class) || '';
			if(typeof name === 'string' || name instanceof String){ 
				name = name.replace(/"/g, "&quot;"); //to ensure double quotes doesn't break the val attr
			}

			if(dom_type && dom_type == 'text_with_list' && rowData && options.multiSelectOps_list.indexOf(rowData.operator) === -1){
				dom_type_class = 'filter-dom filter-' + dom_type;
			}

			if(!dom_type && type == 'operator' && options.ops_list['date'] && options.ops_list['date'][0] && options.ops_list['date'][0].options && _.include(options.ops_list['date'][0].options,name)){
				label = label.split("'x'")[0];
			}
    		if(dom_type == 'text'){	
				//added rowData.name in the class to add validatior for the specific input text
				var placeholder = options.placeholders[dom_type];
				if(text_field_class == 'number_text_field') {
					placeholder = options.placeholders.numeric;
				} else if(text_field_class == 'decimal_text_field') {
					placeholder = options.placeholders.decimal;
				}
    			label = '';
    			input = '<input type="text" name="'+type+'" value="'+name+'" class="dom-value-input '+text_field_class+' '+rowData.name+"_field"+'" placeholder="'+placeholder+'">';
    		}
    		else if(dom_type == 'paragraph'){
    			label = '';
    			input = '<textarea name="'+type+'" value="'+name+'" class="dom-value-input" placeholder="'+options.placeholders[dom_type]+'">'+name+'</textarea>';
    		}
    		else if(dom_type == 'numeric'){
    			label = '';
    			input = '<input type="number" name="'+type+'" value="'+name+'" class="dom-value-input" placeholder="'+options.placeholders[dom_type]+'">';
				if(relative_value && relative_value !== '') {
					input = input.slice(0, input.length - 1) + ' min="1">';
				}
    		}
    		else if(dom_type == 'date'){
    			input = '<input type="hidden" name="'+type+'" value="'+name+'" date-range="'+label+'">'+
    					'<input type="text" class="datepicker-input">';
    		}
            else if(dom_type == 'multi_tags'){
                label = '';
                input = '<input type="text" class="multi-text-tags" name="'+type+'" value="'+name+'" '+ options.disable_default_input +' placeholder="'+translateText('placeholders.text')+'">';
            }
            else if(dom_type == 'text_with_list' && rowData && options.multiSelectOps_list.indexOf(rowData.operator) === -1){
            	label = '';
            	var tag_class = create_obj.is_tag ? 'has-word' : '';
            	if(create_obj.tag_values){ name = create_obj.tag_values; }
    			input = '<input type="text" class="text_with_list '+tag_class+'" name="'+type+'" value="'+name+'" placeholder="'+translateText('placeholders.text')+'">'; 
            }
    		else{
    			input = '<input type="hidden" name="'+type+'" value="'+name+'" '+ options.disable_default_input +'>';
    		}

    		if(label != '' && (type === 'name' || type === 'value')){
				var valueToShow = label;
				if(type === 'value' && rowData && ['virtualsubtype_id', 'type_id'].includes(rowData.name)) {
					valueToShow = label.data || label;
				}
				label = '<span data-ellipsis="true">'+ DOMPurify.sanitize(valueToShow, {ALLOWED_ATTR: []}) +'</span>';
    		}

    		if( type === 'value' && isMultiselectValue ){
    			label = label + '<i class="ficon-close close-pill"></i>';
    		}
			
			// Apply value-only mode hiding
			var hideStyle = '';
			if (options.value_only_mode) {
  				if ((type === 'name' && options.hide_field_name) || (type === 'operator' && options.hide_operator)) {
					hideStyle = ' style="display: none;"';
				} else if (type === 'name' || type === 'operator') {
					hideStyle = ' style="display: inline-block;"';
				}
			}
			
			// Add value-only mode marker for external scripts
			var valueOnlyAttr = options.value_only_mode ? ' data-value-only-mode="true"' : '';
			
			var elm = '<div class="filter-selected ' + dom_type_class + ' '+ (options.showFullTextForSelectedPill ? 'max-width-198' : '')+'" data-type="' + type + '" value="' + name + '" ' + multilevel_key + ' ' + item_id + ' ' + field_id + hideStyle + valueOnlyAttr + '>' +
				label +
				input +
				`${options.generateCustomLabelForSavedConditions ? options.generateCustomLabelForSavedConditions(options, create_obj) : ''}` +
				'</div>';
			if (dom_type == "numeric" && relative_value && relative_value !== '') {
				elm = elm + "<div class='filter-selected' data-type='relative-value' value=''>" + relative_value + "<input type='hidden' name='days-ago' value='days_ago'></div>";
			}
            container.trigger("cf.change", create_obj);
			return elm;
		}

		function editItem(elm){
			var li = elm,
				type = li.parent().attr('data-type'),
				name = li.attr('name'),
				multilevel_key = li.attr('multilevel_key'),
				label = escape_tags(li.text()),
                node_type = li.attr('node_type'),
                path = li.attr('data-path'),
				filter = li.closest('.filter'),
				filter_dropdown = filter.find('.filter-dropdown'),
				edit_item = filter.find('.filter-selected.hide'),
				filter_selected = filter.find('> .filter-selected'),
				hasMultiSelectSupport = isMultiSelectNoOperator(filter_selected, filter) || isMultiselectOperator(filter);

			function getMultilevelLabel(){
				if(type == 'value'){
					var parent_key_name = filter.find('input[name="name"]').val(),
						parent_key = filter.find('input[name="name"]').parent().attr('multilevel_key') || parent_key_name,
						parent_obj = _.find(options.fieldsJSON, function(obj){ return obj.name == parent_key }),
                        p_name = (node_type == 'parser') ? path : label;
					if(Array.isArray(parent_obj.choices) || (parent_obj.type === 'DATE' || parent_obj.type === 'DATE_TIME')){
						var p_obj;
						if (parent_obj.type === 'DATE' || parent_obj.type === 'DATE_TIME') {
							p_obj = parent_obj;
						} else {
							p_obj = _.find(parent_obj.choices, function(p_obj){ return p_obj.name == parent_key_name; });
						}
						if(p_obj.dom_type === "date" || p_obj.type === 'DATE' || p_obj.type === 'DATE_TIME'){
							label = _.find(options.date_placeholders, function(obj){ return obj.name == multilevel_key }).label + '.'+ label;
						}else{
							label = p_obj && _.find(p_obj.choices.choices, function(obj){ return obj.name == multilevel_key; }).label + '.'+ label;
						}
					}
					else if(parent_obj != undefined)
						label = _.find(parent_obj.choices.choices, function(obj){ return obj.name == multilevel_key }).label + '.'+ p_name;
				}
				else{
					label = _.find(options.fieldsJSON, function(obj){ return obj.name == multilevel_key }).label + '.'+ label;
				}

				return label;
			}
			if(edit_item.length){
				if(type == 'name' || type == 'operator'){
					edit_item.nextAll('.filter-selected').remove();
                    handleSubconditionBlock(filter);
				}

				if(li.attr('name') == 'enter_input') {
					createMultilevelInput(li, event, options, edit_item);
					event.stopPropagation();
					return;
				}	
				else if(li.attr('multilevel') != undefined && name !== "select_date" && name !== "date_range"){
					filter.find('.filter-autosuggest').trigger('focus', name);
				}
				else if(multilevel_key != undefined && li.attr('name') !== 'sr_custom_fields'){
					label = getMultilevelLabel();
					edit_item.show().removeClass('hide').after(filter.find('.filter-input'));
					edit_item.replaceWith(createItem({ "label": label, "name": name, "type": type, "dom_type": false, "multilevel_key": multilevel_key, "isMultiselectValue": hasMultiSelectSupport }));
					enforceValueOnlyModeHiding(filter);
					filter.find('.filter-autosuggest').trigger('focus');
				}
				else if (multilevel_key != undefined && li.attr('name') === 'sr_custom_fields'){
					$('.twipsy.in').remove();
					edit_item.remove();
					filter.addClass('sr_field');
                    $('#wf-sr-fields').removeClass('hide');
					event.stopPropagation();
					return;
				}
				else{
					edit_item.show().removeClass('hide').after(filter.find('.filter-input'));
					edit_item.replaceWith(createItem({ "label": label, "name": name, "type": type, "dom_type": false, "multilevel_key": false, "isMultiselectValue": hasMultiSelectSupport }));
					enforceValueOnlyModeHiding(filter);
                    enableSubconditions(filter);
                    handleSubconditionBlock(filter);
				}
			}
			else if(li.attr('name') == 'enter_input') {
				createMultilevelInput(li, event, options, edit_item);
				event.stopPropagation();
				return;
			}
			else if(li.attr('multilevel') != undefined && name !== "select_date" && name !== "date_range"){
				filter.find('.filter-autosuggest').trigger('focus', name);
			}
			else if(multilevel_key != undefined && li.attr('name') !== 'sr_custom_fields'){
				label = getMultilevelLabel();
				filter.find('.filter-input').before(createItem({ "label": label, "name": name, "type": type, "dom_type": false, "multilevel_key": multilevel_key, "isMultiselectValue": hasMultiSelectSupport }));
				filter.find('.filter-autosuggest').trigger('focus');
			}
			else if (multilevel_key != undefined && li.attr('name') === 'sr_custom_fields'){
				filter.addClass('sr_field');
				$('#wf-sr-fields').removeClass('hide');
				event.stopPropagation();
				return;
			}
			else{
				filter.find('.filter-input').before(createItem({ "label": label, "name": name, "type": type, "dom_type": false, "multilevel_key": false, "isMultiselectValue": hasMultiSelectSupport }));
                enableSubconditions(filter);
                handleSubconditionBlock(filter);
				insertCustomDomItem(filter, type, name);
			}
			filter_dropdown.hide();
			
			if(type == 'name'){
				filter.closest('.filter-row').find('.event_nested_field').remove();
			}

			var field_obj = getMultilevelData(filter.find('> .filter-selected'), filter).field_obj;

			if(checkFieldType(name, 'nested_field')){
				handleNestedField(name, filter);
				filter.find('.filter-autosuggest').trigger('focus');
				if(field_obj.field_type != 'no_operator') {
					filter_dropdown.find('li').eq(0).trigger('click');
					filter.find('.filter-input').addClass('prevent');
				}
			}
			else if(checkFieldType(name, 'custom_checkbox')){
				filter.find('.filter-autosuggest').trigger('focus');
				filter_dropdown.find('li').eq(0).trigger('click');
			}
			else if(filter.find('.filter-dom').length){
				filter.trigger('click');
			}
			else{
				if(name !== "select_from_placeholder" && (li.attr('multilevel') == undefined || li.attr('multilevel') != "") && li.attr('multilevel_key') == undefined){
					filter.find('.filter-autosuggest').trigger('focus');
				}

				if(type == 'value' && name == 'date_range'){
					filter.find('input[value="'+name+'"]').after('<input type="text" class="datepicker-input">');

					filter.find('.datepicker-input').bootstrapDaterangepicker({
						format: getDateFormat("filter_format")
		        	}).trigger('focus');
				}
				if(type == 'value' && name == 'select_date'){
					var dateFormat;
					if(jQuery('html').data('dateFormat') != undefined){
						dateFormat = getDateFormat("datepicker");
					} else if (options.date_format){
						dateFormat = options.date_format;
					}
					filter.find('input[value="'+name+'"]').after('<input type="text" class="datepicker-input">');
					filter.find('.datepicker-input').datepicker({
						changeMonth: true, 
						changeYear: true,
						showButtonPanel: false,
						showOn: "both", 
						disabled: false,
						dateFormat: dateFormat || "d M, yy",
						onSelect: function( selectedDate ) {
							if(selectedDate != ''){
								filter.find('input[value="'+name+'"]').closest(".filter-selected").replaceWith(createItem({ "label": selectedDate, "name": 'select_date', "type": 'value', "dom_type": 'date'}));
							}

						}
					});
					filter.find(".ui-datepicker-trigger").trigger('click');
					jQuery("#ui-datepicker-div").css('top','+=15');
				}
				if(type == 'value' && name == 'select_from_placeholder'){
					filter.find('input[value="'+name+'"]').closest(".filter-selected").remove();
					filter.find('.filter-autosuggest').trigger('focus',"select_from_placeholder");
					event.stopPropagation();
					return;
				}

				if(edit_item && (type == 'operator' || (field_obj.field_type == 'no_operator' && type == 'name'))){
					insertCustomDomItem(filter, type, name);
				}
			}
			ItilUtil.handleEllipsis('#'+options.container.attr('id'));
			options.showFullTextForSelectedPill && showFullTextForValue();
        }
        
        function createTextItem(textElement) {
            var filter = textElement.closest('.filter'),
                inputValue = ItilUtil.escapeSpecialChars(textElement.val()),
                isDuplicateText = false,
                $createdText = filter.find('.filter-selected:not(".filter-multi_tags")[data-type="value"]');
            $.each($createdText, function (k, inputDom) {
                if($(inputDom).attr('value') == inputValue) {
                    isDuplicateText = true;
                    return false;
                }
            })
            if(!isDuplicateText) {
				textElement.parent().before(createItem({ "label": inputValue, "name": inputValue, "type": 'value', "dom_type": false, "multilevel_key": false, "isMultiselectValue": true }));
                filter.find('.multi-text-tags').val('');
                ItilUtil.handleEllipsis(filter.find('.filter-selected:not(".filter-multi_tags")').last());
            }
        }

		function insertCustomDomItem(filter, type, name){
			var multilevel_data = getMultilevelData(filter.find('.filter-selected'), filter),
				selected_field = multilevel_data.selected_field,
				field_obj = multilevel_data.field_obj,
				is_relative_field = false,
				dom_type = field_obj.dom_type,
				relative_value = '';
			if(field_obj.dom_type == "date" || field_obj.type === 'DATE' || field_obj.type === 'DATE_TIME'){
				is_relative_field = isDateRelativeField(field_obj, name);
				if(is_relative_field){
					relative_value = options.ops_text[name].split("'x'")[1];
					dom_type = 'numeric';
				}else {
					dom_type = "date";
				}
            }
			if(type == 'operator' && (field_obj.dom_type == 'multi_tags' || field_obj.dom_type == 'text' || field_obj.dom_type == 'paragraph' || field_obj.dom_type == 'numeric' || is_relative_field) && (options.no_value_ops_list).indexOf(name) == -1){
				if(field_obj.dom_type == 'multi_tags' && filter.find('.multi-text-tags').length == 1) {
					return;
				}
				if (field_obj.field_type === 'text_with_list' && _.include(options.tags_operators, name)) { // to create dom for tag operators in rq group condition.
					var item = createItem({ "label": field_obj.label, "name": '', "type": 'value', "dom_type": 'text_with_list', "multilevel_key": false, "isMultiselectValue": false, rowData: field_obj, is_tag: true });
					filter.find('.filter-input').before(item);
					filter.find('.has-word').select2({tags: [], selectOnBlur: true, tokenSeparators: [","], dropdownCssClass: "s2-empty"}).select2("open");
				} else {
					var create_obj = { "label": field_obj.label, "name": '', "type": 'value', "dom_type": dom_type, "multilevel_key": false, "isMultiselectValue": false, "rowData": field_obj, "relative_value": relative_value };
					filter.find('.filter-input').before(createItem(create_obj));
					filter.trigger('click');
				}
			}
			if(field_obj.dom_type == 'no_operator' && type == 'name' && field_obj.field_dom_type == 'text' && field_obj.choices.length == 0) {
				var create_obj = { "label": '', "name": '', "type": 'value', "dom_type": field_obj.field_dom_type, "multilevel_key": false, "isMultiselectValue": false, "rowData": field_obj };
				filter.find('.filter-input').before(createItem(create_obj));
			}
		}

		function isDateRelativeField(field_obj, selected_operator){
			if ((field_obj.dom_type === "date" || field_obj.type === 'DATE' || field_obj.type === 'DATE_TIME') && options.ops_list["date"][0]['groupName'] !== undefined) {
				for (var i = 0; i < options.ops_list["date"].length; i++) {
					if (options.ops_list["date"][i].options.indexOf(selected_operator) !== -1 && options.ops_list["date"][i].groupName === "relative_values") {
						return true;
					}
				}
			}
			return false;
		}

		function getMultilevelData(filter_selected, filter){
            switchFieldsJSON(filter); // switch between condition, suncondition data

            var selected_filter = filter_selected.eq(0),
				selected_field = selected_filter.attr('value'),
				multilevel_key = selected_filter.attr('multilevel_key'),
				has_multilevel = (multilevel_key != undefined) && multilevel_key != "",
				fields_data = has_multilevel ? (_.find(options.fieldsJSON, function(obj){ return obj.name == multilevel_key }).choices) : options.fieldsJSON,
				field_obj = _.find(fields_data, function(obj) { return obj.column_name == selected_field || obj.name == selected_field});
			
			return {
				selected_field: selected_field,
				field_obj: field_obj,
				multilevel_key: has_multilevel ? multilevel_key : false
			};
		}

		function nestedFieldsForMutlilevel(meta){
			var nested_fields = [];
	      	if (meta.dep_dd_label){	
	      		nested_fields.push({"name": meta.dep_dd_name.level2, "label": meta.dep_dd_label.level2, "level": 2, "column_name": null});     		
	      		nested_fields.push({"name": meta.dep_dd_name.level3, "label": meta.dep_dd_label.level3, "level": 3, "column_name": null});
	      	}
	     	return nested_fields;      
		}

		function nestedMapperForMutlilevel(){
			var mapper = {"id_val": {"category": {}, "sub_category": {}, "item_category": {}, "field_mapper": {}},
					"val_id":{"category": {}, "sub_category": {}, "item_category": {}, "field_mapper": {}},
					"parent_val": {}};
			options.fieldsJSON.forEach(function(row_option){
				if(row_option.nested_choices && row_option.nested_choices.length){
					row_option.nested_choices.forEach(function(_category){
						mapper.id_val.category[_category.id] = _category.value;
						mapper.val_id.category[_category.value] = _category.id
						_category['nested_options'].forEach(function(_sub_category){
					    	mapper.id_val.sub_category[_sub_category.id] = _sub_category.value;
					    	mapper.val_id.sub_category[_sub_category.value] = _sub_category.id;
						    _sub_category['nested_options'].forEach(function(_item_category){
						    	mapper.id_val.item_category[_item_category.id] = _item_category.value;
						    	mapper.val_id.item_category[_item_category.value] = _item_category.id;
						    });
					  	});
					});

					row_option.choices.choices.forEach(function(_field_choice){
						mapper.id_val.field_mapper[_field_choice.name] = _field_choice.label;
						mapper.val_id.field_mapper[_field_choice.label] = _field_choice.name;
						for(var ch in _field_choice.choices){
							mapper.id_val.field_mapper[ch] = _field_choice.choices[ch];
							mapper.val_id.field_mapper[_field_choice.choices[ch]] = ch;
							mapper.parent_val[ch] = _field_choice.name;
						}
					});
					return false;
				}
			});

			return mapper;
		}

		function handleNestedField(field_name, rule){
			rule.after(nestedFieldWrapper());
			
			var data = _.find(options.fieldsJSON, function(obj) { return obj.name == field_name}),
				tree = {},
				opts = {};

			if (options.multilevel_nested_field){
				tree = new MultilevelNestedField(data.choices,data.nested_choices, data.meta);
				data.nested_fields = data.meta && nestedFieldsForMutlilevel(data.meta);
			}else{
				tree = new NestedField(data.choices);
			}

			// ['string_ch_02', 'string_ch_03']
			if(data.nested_fields.length) {
				data.column_data = [data.nested_fields[0].column_name || data.nested_fields[0].name];
				if(data.nested_fields[1]) {
					data.column_data[1] = data.nested_fields[1].column_name || data.nested_fields[1].name;
				}
			}

			if(!data.nested_fields.hasOwnProperty('subcategory')){
				data.nested_fields = {
								  "subcategory": {
								    "name": data.nested_fields[0].name,
								    "label": data.nested_fields[0].label
								  },
								  "items": {
								    "name": data.nested_fields[1] && data.nested_fields[1].name,
								    "label": data.nested_fields[1] && data.nested_fields[1].name
								  }
								};
			}

			opts = { category_name: data.name, initData: { value: '--', nested_rules: undefined }, 
						nested_fields: data.nested_fields, type: 'filter' };

			if(options.multilevel_nested_field)
				rule.closest('.filter-row').find('.nested_field').multilevel_nestedselect(tree, opts, 'value', '');
			else
				rule.closest('.filter-row').find('.nested_field').nestedselect(tree, opts, 'value', '');
		}

		function nestedFieldWrapper(){
			return '<div class="event_nested_field">'
						+'<div class="nested_field filter-selected" data-type="value"></div>'
					+'</div>';
		}

		function checkFieldType(field_name, field_type) {
			return _.filter(options.fieldsJSON, function(obj) {
                // 3, 4 - dependent_keys, refer from workflow/constants.js
                if (options.multilevel_nested_field && obj.field_options &&  _.contains(['3', '4'], obj.field_options.field_type) && field_type === 'nested_field' && obj.name === field_name)
					return true;
				else if(field_type == 'nested_field')
					return obj.name == field_name && (obj.nested_fields && obj.nested_fields.length != 0);
				else
					return obj.field_type == field_type && obj.name == field_name;
			}).length;
		}

		function getSelectedChoices(filter_row){
			var ids = [];
			filter_row.find('[name="value"]').each(function(){
				ids.push($(this).val());
			});
			return ids;
		}

		function isMultiselectOperator(filter_row){
			var selected_operator = filter_row.find('[name="operator"]');
			selected_operator = selected_operator.length && selected_operator.val();
			return (selected_operator && (options.multiSelectOps_list).indexOf(selected_operator) != -1);
		}

		function isMultiSelectNoOperator(filter_selected, filter){
			var multilevel_data = getMultilevelData(filter_selected, filter);
			return (multilevel_data && multilevel_data.field_obj && multilevel_data.field_obj.dom_type == "no_operator_multiselect");
		}

		function translateText(key){
			return I18n.t('js_translations.filter_component.'+key);
		}

		function getPopupIdprefix(selected_field, selected_choice) {
			var prefix = '';
			if (selected_field === 'populate') {
				prefix = 'set_';
			} else if (selected_field === 'remove') {
				prefix = 'remove_';
			}
			return prefix + selected_choice;
		}

		function fetchLevel(field_obj, li, selectedChoices) {
			var selectedChoicesExist = selectedChoices.length > 0, isChoiceNotSelected;
			$.each(field_obj, function (k, location) {
				isChoiceNotSelected = ( selectedChoicesExist && location.metadata && location.metadata.id ) ? selectedChoices.indexOf(location.metadata.id.toString()) == -1 : true
				if(isChoiceNotSelected) {
					if(location.metadata.id === ""){
						li += "<li name  value class='level" + location.metadata.level + "'>" + location.metadata.name + "</li>";
					}
					else{
						li += "<li name=" + location.metadata.id + "  value=" + location.metadata.id + " class='level" + location.metadata.level + "'>" + location.metadata.name + "</li>";
					}
				}
				if (typeof (location.children) !== 'undefined') {
					li = fetchLevel(location.children, li, selectedChoices);
				}
			})
			return li;
		}

		function includesAll(list_1, list_2){
			return _.every(list_2, function (x) { return _.contains(list_1, x); });
		}

		function isDatefirstLevelFilter(filterlist){
			if (_.isEmpty(options.date_placeholders)){
				return false 
			}
			var placeholders = options.date_placeholders.map(function(obj){return obj.name});
			var listnames = filterlist.map(function(){return jQuery(this).attr('name')});
			return includesAll(placeholders, listnames);
		}

		function selectNestedLevels(popup_column, checkbox_list, action, id, checked) {
			var ids = id.split(','),
				ids_length = ids.length;

			// "Set Options" master list/ left side box
			if (action === 'populate' && ids_length !== 1 && !popup_column.hasClass("selected-list")) {
				// retain parent level selection when alteast one sublevel is checked
				var sublevel_name = id.substring(0, id.lastIndexOf(',')+1); // ex: '11,22' -> '11,'
				var has_checked_siblings = checkbox_list.filter('[name^="'+sublevel_name+'"]:checked').length; // find all the same level choices
				if(has_checked_siblings){
					checked = true;
				}

				// selected elem is thrid level, select its 2nd level choice also
				if (ids_length === 3) {
					popup_column.find("input[name='" + [ids[0], ids[1]].join(',') + "']").prop({
						"checked": checked,
						"disabled": checked
					});
				}
				// selected elem is 2nd level, select its 1st level choice also
				popup_column.find("input[name='" + ids[0] + "']").prop({
					"checked": checked,
					"disabled": checked
				});
			} 
			// Selected list / right side box
			else if ((action === 'remove' && ids_length !== 3) || (action === 'populate' && popup_column.hasClass("selected-list"))) {
				/* handle sublevel choices 
				 	ex: 2nd level is selected, select all the 3rd level choices
				 	selector name starts with "11,22," for [name="11,22,123"]
				*/
				checkbox_list.filter('[name^="'+id+',"]').each(function () {
					if (action === 'remove' && jQuery(this).prop('disabled') && popup_column.hasClass("selected-list")) {
						jQuery(this).prop({ "checked": checked, "disabled": true });
					} else {
						jQuery(this).prop({ "checked": checked, "disabled": checked });
					}
				});
			}
		}

		function initializeValueOnlyMode() {
  			// Clear any existing rows first
			var filterList = container.find('.filter-list');
			filterList.empty();

  			// Create single row with pre-populated values
			filterList.append(createRow());
			var filter = filterList.find('.filter').last();

  			// Create field name and operator items
			var fieldItem = createItem({ 
				"label": options.default_field, 
				"name": options.default_field, 
				"type": 'name', 
				"dom_type": false, 
				"multilevel_key": false 
			});

			var operatorItem = createItem({ 
				"label": options.ops_text[options.default_operator] || options.default_operator, 
				"name": options.default_operator, 
				"type": 'operator', 
				"dom_type": false, 
				"multilevel_key": false 
			});

  			// Insert field name and operator before the input  
			filter.find('.filter-input').before(fieldItem + operatorItem);

  			// Hide elements if requested
			if (options.hide_field_name) {
				filter.find('[data-type="name"]').hide();
			}
			if (options.hide_operator) {
				filter.find('[data-type="operator"]').hide();
			}

  			// Set max limit to 1 to prevent additional rows
			options.maxLimit = 1;

  			// Focus on value input without triggering events that might add rows
			setTimeout(function() {
				filter.find('.filter-autosuggest').focus();
			}, 50);
		}
    	
		function enforceValueOnlyModeHiding(filter) {
			if (!options.value_only_mode) return;
			
			filter = filter || container.find('.filter');
			filter.each(function() {
				var $filter = $(this);
				if (options.hide_field_name) {
					$filter.find('[data-type="name"]').hide();
				}
				if (options.hide_operator) {
					$filter.find('[data-type="operator"]').hide();
				}
				
				// Also hide add/delete buttons if specified
				if (options.hide_add_row) {
					container.find('.add-filter-row').hide();
				}
				if (options.hide_delete_row) {
					$filter.closest('.filter-row').find('.remove-filter-row').hide();
				}
			});
		}

    	function attachEvents(){
			container.on('focus.conditionFilter', '.filter-autosuggest', function(event, multilevel_key){
				event.stopPropagation();
				var li = '',
					input = $(this).val(''),
					type_list = options.type_list,
					filter = input.closest('.filter'),
					filter_selected = filter.find('> .filter-selected'),
					type = type_list[filter_selected.length],
					selected_operator_val = filter_selected.eq(1).attr('value'),
					custom_input_box = container.find('.filter-pill-input'),
					multilevel_data = getMultilevelData(filter_selected, filter),
					hasMultiselectSupport = (multilevel_data && multilevel_data.field_obj && multilevel_data.field_obj.dom_type == "no_operator_multiselect") ||
											(multilevel_data.field_obj.dom_type != 'multi_tags') && isMultiselectOperator(filter);
				// prevent IE to focus again for multilevel dropdown
				if(jQuery.browser.msie && multilevel_key == undefined && event.isSimulated){
					filter.find('.filter-dropdown').show();
					return;
                }

				// hide custom input box when clicked on other fields
				if(custom_input_box.length && custom_input_box.is(':visible') && filter.find('.filter-pill-input').length == 0){
					custom_input_box.closest('ul').find('.multilevel-nav').trigger('click');
				}

				if(filter_selected.length){
					var type_count = 0;

					// restrict populating values
					if(type == 'value' && (options.no_value_ops_list).indexOf(selected_operator_val) != -1){
						type = '';
					}
					else if((filter_selected.length >= 3 && hasMultiselectSupport) || (filter_selected.length >= 2 && multilevel_data.field_obj.dom_type == "no_operator_multiselect") ){
						type = type_list[2]; // value
					}
					else{ // handling name and value only case
						if(multilevel_data.field_obj.dom_type == "no_operator" || multilevel_data.field_obj.dom_type == "no_operator_multiselect"){
							type_count = 1;
						}

						type = type_list[filter_selected.length + type_count];
					}
				}
				if(multilevel_key === "select_from_placeholder"){
					type = 'value';
				}

				if(type === 'value' && multilevel_data && multilevel_data.field_obj && multilevel_data.field_obj.autocomplete) {
					input.attr('placeholder', options.placeholders.search);
				} else {
					input.attr('placeholder', options.placeholders.default);
				}
				filter.addClass('active');
				filter.find('.filter-dropdown .nope').remove();

				if(filter.find('.filter-selected.hide').length){
					type = filter.find('.filter-selected.hide').attr('data-type');
				}
				// removing popup element when different action is selected
				if (type !== '' && !(multilevel_data.selected_field === 'populate' || multilevel_data.selected_field === 'remove')) {
					var popup_element_length = filter.next('.popup-widget').length;
					if (popup_element_length !== 0) {
						filter.next('.popup-widget').remove();
					}
				}
				if(type == 'name'){
					if(options.unique_selection){
						var selected_fields = [];
						var excludedFilters = options.excluded_filters_when_one_from_list_selected || [];
						var excludedFiltersSet = new Set(excludedFilters);
						var hasExcludedFilter = false;
						container.find('.filter-selected:first-child').each(function(){
							var selectedFilterName = $(this).find('input').val();
							if(excludedFiltersSet.has(selectedFilterName)) {
								hasExcludedFilter = true;
							}
							selected_fields.push(selectedFilterName);
						});
						
						// If any excluded filter is present, add all excluded filters to prevent them from showing
						if(excludedFilters.length && hasExcludedFilter) {
							excludedFilters.forEach(function(excludedFilter) {
								if(!selected_fields.includes(excludedFilter)) {
									selected_fields.push(excludedFilter);
								}
							});
						}
					}

					if(multilevel_key){
						var fields_data = _.find(options.fieldsJSON, function(obj){ return obj.name == multilevel_key });

						li += '<li class="multilevel-nav"><i class="ficon-arrow-left mr8"></i>'+fields_data.label+'</li>'; // Multilevel Back Action

						$.each(fields_data.choices, function(){
							if(this.field_type !== "custom_content" && this.field_type !== "custom_static_rich_text"){
					    	li += '<li name="'+this.name+'" multilevel_key="'+multilevel_key+'">'+this.label+'</li>';
					      }
					    });
					}
					else{
						$.each(options.fieldsJSON, function(){
					    	if((options.unique_selection && selected_fields.indexOf(this.name) == -1) || (!options.unique_selection && !this.multilevel)){
					        	li += '<li name="'+this.name+'">'+this.label+'</li>';
					    	}
					    	else{
						    	if(this.multilevel && this.label != undefined){
						        	li += '<li name="'+this.name+'" multilevel>'+this.label+'<i class="ficon-arrow-right ml8 pull-right"></i></li>';
						    	}
						    	else if(!options.unique_selection){
						    		li += '<li name="'+this.name+'">'+this.label+'</li>';
						    	}
						    }
					    });
					}
				}
				else if(type == 'operator'){
					var job_title_obj = _.find(options.fieldsJSON, function(obj){ return obj.name == "job_title" }); // job_title_operator -> added to handle erm check
					if(multilevel_data.selected_field === 'job_title' && job_title_obj && job_title_obj.field_type === 'text_with_list'){
						multilevel_data.field_obj.dom_type = 'text_with_list';
					}
					if(options.multilevel_nested_field){
						if(multilevel_data.field_obj.type === 'DATE' || multilevel_data.field_obj.type === 'DATE_TIME') {
							$.each(options.ops_list.date, function(){
								if(this !== null && this.groupName !== undefined) {
									li += '<span class = "bold pl5 pb5" name="'+options.ops_text[this.groupName]+'"><strong>'+options.ops_text[this.groupName]+'</strong></span>';
									$.each(this.options, function(){
										li += '<li name="'+this+'">'+options.ops_text[this]+'</li>'
									});
								}else {
									li += '<li name="'+this+'">'+options.ops_text[this]+'</li>';	
								}
							});
						} else {
							$.each(options.ops_list.choicelist, function(){
								li += '<li name="'+this+'">'+options.ops_text[this]+'</li>';
							});
						}
					}else{
						$.each(options.ops_list[multilevel_data.field_obj.dom_type], function(){
							if(this !== null && this.groupName !== undefined){
								li += '<span class = "bold pl5 pb5" name="'+options.ops_text[this.groupName]+'"><strong>'+options.ops_text[this.groupName]+'</strong></span>';
								$.each(this.options, function(){
									li += '<li name="'+this+'">'+options.ops_text[this]+'</li>';
								});
							}
				            else{
								li += '<li name="'+this+'">'+options.ops_text[this]+'</li>';}
				        });
					}
				}
				else if(type == 'value' && (options.no_value_ops_list).indexOf(selected_operator_val) == -1){
					var selected_field = multilevel_data.selected_field,
						field_obj = multilevel_data.field_obj;
					if(selected_field === "job_title" && multilevel_data.field_obj.dom_type == 'text_with_list' && options.multiSelectOps_list.indexOf(selected_operator_val) === -1) {
						field_obj.dom_type = 'text';
					}
					// autocomplete search
					if((options.searchable_fields.indexOf(selected_field) != -1 || options.searchable_fields.indexOf(field_obj.data_source) != -1) && Object.keys(field_obj.choices || {}).length === 0){
						li = searchPlaceholder(li);
						input.attr('placeholder', options.placeholders.search);
					}
					else if (options.nestedLocations.indexOf(selected_field) != -1 && Object.keys(field_obj.location_choices || {}).length === 0) {
							var selectedValues = field_obj.field_type == 'no_operator_multiselect' ? getSelectedChoices(filter) : [];
							li = fetchLevel(field_obj.choices, li, selectedValues);
					}
					else{
						if(multilevel_key && multilevel_key !== "select_from_placeholder"){
							if(field_obj.dom_type === "date" || field_obj.type === 'DATE' || field_obj.type === 'DATE_TIME'){
								var fields_data = _.find(options.date_placeholders, function(obj){ return obj.name == multilevel_key });
							}else{
								var fields_data = _.find(field_obj.choices.choices, function(obj){ return obj.name == multilevel_key });
							}
							

							li += '<li class="multilevel-nav"><i class="ficon-arrow-left mr8"></i>'+fields_data.label+'</li>'; // Multilevel Back Action
							
                            if(fields_data.type === 'parser'){
								var node_type = fields_data.type;
                                $.each(fields_data.choices, function(key, value) {
                                    var f_value = value.value,
                                        translated_type = I18n.t('js_translations.workflow_parser.json_table.type_list.'+value.type),
                                        parser_class =  _.include(WORKFLOW_CONSTANTS.PARSER_COLLECTION_TYPES, value.type) ? 'parser_parent disabled': '';

                                    li += '<li name="' + key + '" multilevel_key="' + multilevel_key + '"data-path=" '+ value.name + '" node_type="' + node_type + '" style="margin-left:' +(value.indent)*20+'px" class = "parser_indent ' + parser_class +'" data-parser_type="'+translated_type +'">' + f_value + '</li>';
                                });
                            }
                            else {
                                if(_.isEmpty(fields_data.choices) && field_obj.dom_type === "date"){
                                  li += '<li multilevel_key="'+multilevel_key+'" class = "parser_parent disabled" >'+options.placeholders.no_datefields+'</li>';	
                                } else {
                                  var webreq_class = "", node_type = fields_data.type;
                                  var selected_choices = [];
                                  if(hasMultiselectSupport && filter_selected.length >= 3 || (field_obj.dom_type === 'no_operator_multiselect')){
                                    selected_choices = getSelectedChoices(filter);
                                  }
                                  $.each(fields_data.choices, function(key, value){
                                    if(node_type == 'webrequest' && key != 'status_code')
                                      webreq_class = 'avoid webreq_resp disabled';
                                    if (options.hasMultiLevelValArray) {
                                      li += renderMultiLevelFields(selected_choices, multilevel_key, key, value, webreq_class)
                                    } else if(value && value.name !== undefined){
                                      li += '<li name="'+value.name+'" multilevel_key="'+multilevel_key+'">'+value.label+'</li>';	
                                    }else if(typeof(workflowModal) == 'undefined' || !(key === 'sr_custom_fields' && workflowModal.workspace_data.current == 1)){
                                      li += '<li name="'+key+'" class="'+webreq_class+'" multilevel_key="'+multilevel_key+'">'+value+'</li>';
                                    }
                                  });
                                }
                            }
						} else if (multilevel_key === "select_from_placeholder" || ((field_obj.dom_type == 'date' || field_obj.type === 'DATE' || field_obj.type === 'DATE_TIME') && isDatefirstLevelFilter(filter.find('.filter-dropdown li')))) {
							$("#ui-datepicker-div").hide();
							$.each(options.date_placeholders, function () {
								if (this.multilevel && this.label != undefined) {
									li += '<li name="' + this.name + '" multilevel>' + this.label + '<i class="ficon-arrow-right ml8 pull-right"></i></li>';
								}
								else if (!options.unique_selection) {
									li += '<li name="' + this.name + '">' + this.label + '</li>';
								}
							});
						}else {
							var selected_choices = [];
							if(hasMultiselectSupport && filter_selected.length >= 3 || (field_obj.dom_type == 'no_operator_multiselect')){
								selected_choices = getSelectedChoices(filter);
							}
							if(field_obj.dom_type == 'date' || field_obj.type === 'DATE' || field_obj.type === 'DATE_TIME'){
								if(!isDateRelativeField(field_obj, selected_operator_val))
								{
									if (selected_operator_val == "is_in_the_range" || selected_operator_val == "between" ){
										field_obj.choices = {"choices": [{name: "date_range", label: translateText('placeholders.select_time_period'), multi_level: false}]}
									}else if(field_obj.dom_type == 'date' || field_obj.type === 'DATE' || field_obj.type === 'DATE_TIME'){
										 field_obj.choices = {"choices": [{name: "select_date", label: translateText('placeholders.select_date'), multi_level: false},{name: "select_from_placeholder", label: translateText('placeholders.select_from_placeholder'), choices: options.fieldsJSON}]};
									}
									$("#ui-datepicker-div").hide();
									$.each(field_obj.choices, function (key, value) {
										$.each(value, function(key1, value1){
											li += '<li name="'+this.name+'" multilevel>'+this.label+'<i class="ficon-arrow-right ml8 pull-right"></i></li>';
										});
									});
								}
							}else{
								$.each(field_obj.choices, function(key, value){
									if(key == 'choices'){ // multilevel data
										if (options.hasMultiLevelValArray) {
											li += renderMultiLevelFieldsCategories(value, selected_choices)
										} else {
											$.each(value, function(key1, value1){
												li += '<li name="'+this.name+'" multilevel>'+this.label+'<i class="ficon-arrow-right ml8 pull-right"></i></li>';
											});
										}
									}
									else{
										var raw_key = key;
										if(typeof key === 'string'){
											key = key.replace(/"/g, "&quot;"); // to ensure double quotes doesn't break the name attr
										}
										if((hasMultiselectSupport || field_obj.dom_type == 'no_operator_multiselect') && (selected_choices.length == 0 || selected_choices.indexOf((value.id || raw_key)) == -1)){
											li += '<li name="'+(value.id || key)+'">'+DOMPurify.sanitize((value.name || value), {ALLOWED_ATTR: []})+'</li>';
										}
										else if(!hasMultiselectSupport){
											if(key === ""){
												li = '<li name="'+key+'">'+DOMPurify.sanitize(value, {ALLOWED_ATTR: []})+'</li>' + li;
											} else if(['virtualsubtype_id', 'type_id'].includes(field_obj.name)) {
												let optionId = value.metadata ? value.metadata.id : key;
												let optionValue = value.metadata ? value.metadata.name : ((value && value.data) || value);
												li += '<li name="'+optionId+'">'+ DOMPurify.sanitize(optionValue, {ALLOWED_ATTR: []}) +'</li>';
											} else{
												li += '<li name="'+key+'">'+ DOMPurify.sanitize(value, {ALLOWED_ATTR: []}) +'</li>';
											}
										}
									}
								});
							}
							if (Object.keys(field_obj.choices || {}).length !== 0 && (options.searchable_fields.indexOf(selected_field) != -1 || options.searchable_fields.indexOf(field_obj.data_source) != -1) && options.nestedLocations.indexOf(selected_field) === -1){
								li += '<hr />';
								li = searchPlaceholder(li);
							}else if (options.nestedLocations.indexOf(selected_field) != -1 && Object.keys(field_obj.location_choices || {}).length !== 0){
								li += '<hr />';
								li = fetchLevel(field_obj.location_choices, li, []);
							} 
						}
					}
				}
				if ((type == '' || (type == 'value' && filter.next('.event_nested_field').length)) || li === "") {
					input.parent().addClass('prevent');
					filter.find('.filter-dropdown').hide();
					var selected_field = multilevel_data.selected_field;
					var selected_choice = filter.find(".filter-selected").last().attr('value');
					var popup_element = filter.next('.popup-widget');
					//Integrating popup element for populate and remove action
					if (type == '' && (selected_field === 'populate' || selected_field === 'remove')) {
						var data = {},
							id_name = getPopupIdprefix(selected_field, selected_choice);
						if( id_name !== popup_element.attr('id')){
							if (jQuery(".popup-widget#" + id_name).length != 0) {
								var popup = jQuery(".popup-widget#" + id_name);
								var offset_top = popup.prev(".filter").offset().top;
								jQuery('html, body').animate({
									scrollTop: offset_top - 80
								}, 500);
								popup.prev(".filter").find('.filter-autosuggest').trigger('focus');
								filter.parent().remove();
							} else {
								filter.next(".popup-widget").remove();
								data.choice_options = multilevel_data.field_obj.options[selected_choice];
								$.each(data.choice_options, function(key, value){
									data.choice_options[key] = unescapeHtml((DOMPurify.sanitize(value, {ALLOWED_ATTR: []})))//to ensure double quotes doesn't break the val attr
								});
								data.field_name = multilevel_data.field_obj.choices[selected_choice];
								if (selected_choice === 'responder_id') {
									data.choice_options = {};
								}
								var popup_template = HBSUtils.getTemplate('filter-component/popup');
								$(this).closest(".filter-row").append('<div class ="popup-widget pull-left" id =' + id_name + '></div>');
								new HBSComponent({
									el: filter.next('.popup-widget'),
									compiledTemplateFn: popup_template,
									data: data,
								});
								if((selected_choice === 'responder_id' || selected_choice === 'department_id') || (multilevel_data.field_obj.lookupFields !== undefined && multilevel_data.field_obj.lookupFields[selected_choice] !== undefined)){
									jQuery(".popup-widget#" + id_name + " ul.option-list").find("input[name=select-all]").parent().remove();
								}
							}
						}
					}
				}
				else{
					input.parent().removeClass('prevent');
			    	filter.find('.filter-dropdown').show()
			            .css({ 'top': input.position().top + input.height(),
						       'left': getFilterDropDownPosition(input.position().left) })
						.find('ul').attr('data-type', type).html(li);
					if(type=='value' && filter.find('[name="operator"]').length == 0) {
						filter.find('.filter-dropdown ul').scrollTop(0);
					}
                    filter.find('ul').removeClass('custom-input-filter');
                    if (options.text_placeholder){
                    	WF_UTILS.hidePlaceholderDialog();
                    }
			    	filter.find('.filter-dropdown li').eq(0).addClass('hover');
				}
				if (options.value_only_mode && !filter.find('.filter-dropdown ul').find('li, p').length) {
					filter.find('.filter-dropdown ul').append('<p class="nope">' + options.placeholders.not_found + '</p>');
				}
                if((!type || type == 'value') && multilevel_data.field_obj.field_type === 'multi_tags') {
                    if(filter.find('.multi-text-tags').length == 0) {
                        filter.find('.filter-input').before(createItem({ "label": '', "name": '', "type": 'value', "dom_type": 'multi_tags', "multilevel_key": false, "isMultiselectValue": false}));
                    }
				}
				if(options.handle_unique_selection_btn) {
					handleAddBtnForUniqueSelection();
				}
			});

			container.on('blur.conditionFilter', '.filter-autosuggest', function(event){
				// Prevent the below event for the custom text/numeric component, since it hides the dropdown while user types in the box inside the dropdown
				if(!($(event.relatedTarget).attr('multilevel_key') && $(event.relatedTarget).attr('multilevel_key') == 'enter_input')) {
					$(this).trigger($.Event( 'keydown.conditionFilter', { keyCode: keys.ESC } ));
				}
			});

			// click on filter row
			container.on('click.conditionFilter', '.filter', function(event){
				event.stopPropagation();

				var filter = $(this),
				filter_dom_input = filter.find('.dom-value-input');
				
				if(filter_dom_input.length){
					filter_dom_input.trigger('focus');
					filter.find('.filter-input').addClass('prevent');
				}
				else{
					if(filter.find('.filter-dropdown li[multilevel_key]').length || filter.find('.filter-dropdown input[multilevel_key]').length || filter.find('.filter-dropdown textarea[multilevel_key]').length){
						filter.find('.filter-dropdown').show();
					}
					else{
						filter.find('.filter-autosuggest').trigger('focus');
					}
					if(filter.find('.filter-dropdown input').length > 0 && filter.find('.filter-dropdown input').attr('multilevel_key') === 'enter_input') {
						filter.find('.filter-dropdown input').focus();
						return;
                    }
                    if(filter.find('.multi-text-tags').length > 0) {
                        filter.find('.multi-text-tags').focus();
                    }
				}
			});

			// Event to handle submit button inside custom text/numeric component
			container.on('click.conditionFilter', '.pill-submit button', function(event) {
				var li = $(event.target),
					$filterDropdown = li.closest('.filter-dropdown'),
					$inputEl = $filterDropdown.find('input'),
					$targetEl = $inputEl.length > 0 ? $inputEl : $filterDropdown.find('textarea'),
					value = DOMPurify.sanitize($targetEl.val().trim().replace(/"/g,'')),
					type = 'value',
					name = $targetEl.attr('name'),
					multilevel_key = li.attr('multilevel_key'),
					label = value,
					filter = li.closest('.filter'),
					filter_dropdown = filter.find('.filter-dropdown'),
					edit_item = filter.find('.filter-selected.hide'),
					filter_selected = filter.find('> .filter-selected');
                
                if (options.text_placeholder){
                    WF_UTILS.hidePlaceholderDialog();
                }
                if(value == ''){
                    $targetEl.val('').focus(); // reset if input contains xss content
                }
     			else if($targetEl.valid() && value){
     				if(edit_item.length) {
     					var unEscapedValue = unescapeHtml(value);
						edit_item.find('span').text(unEscapedValue);
						edit_item.attr('value', unEscapedValue);
						edit_item.find('input').val(unEscapedValue);
     					edit_item.removeAttr('multilevel_key')
					} else {
						filter.find('.filter-input').before(createItem({ "label": label, "name": label, "type": type, "dom_type": false, "multilevel_key": false}));
					}
					insertCustomDomItem(filter, type, name);

					filter_dropdown.hide();
					setTimeout(function() {
						ItilUtil.handleEllipsis('#'+options.container.attr('id'));
					})

					filter.find('.filter-autosuggest').trigger('focus');

					if(edit_item.length) {
						filter_dropdown.hide();
						edit_item.show().removeClass('hide');
						filter.find('.filter-input').addClass('prevent').insertAfter(filter.find('.filter-selected').last());
					}
     			}

				event.stopPropagation();
			});

			container.on('keydown.conditionFilter', '.dom-value-input', function(event){
				if(event.keyCode == keys.LEFT || event.keyCode == keys.RIGHT) return;

				var input = $(this),
					filter = input.closest('.filter');

				if(event.keyCode == keys.BACKSPACE && input.val() == ''){
					event.preventDefault();
					
					// In value-only mode, only allow removing value elements
					if (options.value_only_mode) {
						filter.find('.filter-selected[data-type="value"]').remove();
						filter.trigger('click');
						return;
					}
					
					if(filter.find('.filter-selected[data-type="operator"]').length == 0) {
						filter.find('.filter-selected').remove(); // remove name dropdown if field does not have operator
					} else {
						filter.find('.filter-selected:not([data-type="name"])').remove();
					}
					filter.trigger('click');
				}
			});

			container.on('keydown.conditionFilter', '.multi-text-tags', function(event){
				var input = $(this),
					filter = input.closest('.filter');
				if(event.keyCode == keys.BACKSPACE && input.val() == ''){
					var filterInputPrev = input.parent().prev('.filter-selected');
					
					// In value-only mode, only allow removing value elements
					if (options.value_only_mode) {
						if(filterInputPrev.data('type') == 'value') {
							filterInputPrev.remove();
						}
						return;
					}
					
					if(filterInputPrev.data('type') == 'value') {
						filterInputPrev.remove();
					} else if(filterInputPrev.data('type') == 'operator') {
						input.parent().remove();
						filterInputPrev.remove();
						filter.trigger('click');
					}
				}
			});

			container.on('keydown.conditionFilter', '.filter-autosuggest', function(event){
				var input = $(this),
					filter = input.closest('.filter'),
					filter_dropdown = filter.find('.filter-dropdown');
				if(event.keyCode == keys.ESC){
					var edit_item = filter.find('.filter-selected.hide');

					if(edit_item.length){
						edit_item.show().removeClass('hide');
						filter.find('.filter-input').addClass('prevent').insertAfter(filter.find('.filter-selected').last());
					}
					filter.find('.filter-selected').show();
					// Apply value-only mode hiding
					if (options.value_only_mode) {
						enforceValueOnlyModeHiding(filter);
					}
					filter_dropdown.hide();
					filter.removeClass('active');
				}
				else if(event.keyCode == keys.BACKSPACE && input.val() == ''){
					$('.twipsy.in').remove();
					var filterInput = input.closest('.filter-input');
					var prevSelected = filterInput.prev('.filter-selected');
					
					// In value-only mode, only allow removing value elements
					if (options.value_only_mode) {
						if(prevSelected.attr('data-type') == 'value') {
							prevSelected.remove();
							handleSubconditionBlock(filter);
						}
						filter_dropdown.hide();
						input.focus();
						return;
					}
					
					prevSelected.remove();
					filterInput.next('.filter-selected.hide').remove();
					if((prevSelected.attr('data-type') == 'name' && filter.find('.filter-selected').length)) {
						filter.find('.filter-selected').remove(); // remove operator and value if name is removed
					}
                    handleSubconditionBlock(filter);
					filter_dropdown.hide();
					input.focus();
				}
				else if(event.keyCode == keys.ENTER && !input.parent().hasClass('prevent')){
					event.preventDefault();
					filter_dropdown.find('li.hover').trigger('click');
				}
				else if(event.keyCode == keys.DOWN){
					if(filter_dropdown.find('li').length > 1 && !filter_dropdown.find('li:visible').last().hasClass('hover')){
						filter_dropdown.find('li.hover').removeClass('hover').nextAll('li:visible:first').addClass('hover');

						filter_dropdown.find('ul').scrollTop(filter_dropdown.find('li.hover').index('li:visible') * 26);
					}
				}
				else if(event.keyCode == keys.UP){
					if(filter_dropdown.find('li').length > 1 && !filter_dropdown.find('li:visible').first().hasClass('hover')){
						filter_dropdown.find('li.hover').removeClass('hover').prevAll('li:visible:first').addClass('hover');

						filter_dropdown.find('ul').scrollTop(filter_dropdown.find('li.hover').index('li:visible') * 26);
					}
				}
			});

			container.on('keyup.conditionFilter', '.filter-autosuggest', _.debounce(function(event){
				if(event.keyCode == keys.LEFT || event.keyCode == keys.RIGHT || event.keyCode == keys.UP || event.keyCode == keys.DOWN) return;

				var input = $(this),
					term = $.trim(input.val()),
					filter = input.closest('.filter'),
					field_type = filter.find('.filter-selected:not(.hide)').eq(0).attr('value'),
					filter_dropdown = filter.find('.filter-dropdown'),
					filter_li = filter_dropdown.find('li'),
          			field_obj = getMultilevelData(filter.find('.filter-selected'), filter).field_obj,
          			static_value = '';
				
				filter_dropdown.find('.nope').remove();

	            if((options.searchable_fields.indexOf(field_type) != -1 || options.searchable_fields.indexOf(field_obj.data_source) != -1) && filter.find('.filter-selected').length > 1){
                	if(field_obj.choices.length !==0 && field_obj.choices['choices']  !== undefined && field_obj.choices['choices'].length !== 0){
                  		static_value = staticChoices(filter, field_obj);
                	}
					if(field_obj.data_source){
						var form = this.closest(".br_form");
					    var item_id = jQuery(form).find("#item-name").attr('data-id');
                        var parent_mod = options.fieldsJSON[0].name;
						autocompleteLookup(filter, filter_dropdown, field_obj, item_id, term, static_value, parent_mod);
					}else{
						searchAutocompleteFields(filter, filter_dropdown, field_type, term, static_value, field_obj);
					}
				}
	            else if(term != ''){
	            	term = term.toUpperCase();
	                filter_li.removeClass('hover');
	                filter_li.each(function(i,elm) {
	                    var el_text = $(elm).text().trim();
	                    
	                    if(el_text.toUpperCase().indexOf(term) >= 0){
	                        $(elm).removeClass('hide');
	                    }else{
	                        $(elm).addClass('hide');
	                    }
	                });
	                filter_li.not('.hide').first().addClass('hover');

	                if(filter_dropdown.find('li:visible').length == 0){
	                    filter_dropdown.find('ul').append($('<p class="nope" />').text(options.placeholders.not_found));
	                }
	            }else{
	                filter_li.removeClass('hide');
	            }
            }, 100));
            
            container.on('keyup.conditionFilter', '.multi-text-tags', function(event){
                if(event.keyCode == keys.ENTER && $(this).val() != '') {
                    createTextItem($(this));
                }
            });

			// click on selected item in filter row
			container.on('click.conditionFilter', '.filter .filter-selected', function(event){
				event.stopPropagation();

				if($(this).hasClass('filter-dom')) return;

				var filter = $(this).closest('.filter');

				filter.find('.filter-input').removeClass('prevent').insertBefore($(this).addClass('hide').hide());
				filter.find('.filter-autosuggest').trigger('focus');
			});

			container.on('mouseenter.conditionFilter mouseleave.conditionFilter', '.filter-dropdown li', function(event){
				$(this).addClass('hover').siblings().removeClass('hover');
			});
			

			// Prevent hiding dropdown before clicking on input blur
			container.on('mousedown.conditionFilter', '.filter-dropdown li', function(event){
				event.preventDefault();
			});

			container.on('click.conditionFilter', '.filter-dropdown li', function(event){
				container.find('.error').removeClass('error').end().find('.filter-error').remove();
				if($(this).hasClass('multilevel-nav')){
					$(this).closest('.filter').find('.filter-autosuggest').trigger('focus');
				}
				else
					editItem($(this));
			});

			// Add Condition link
			container.on('click.conditionFilter', '#'+options.add_btn_id, function(event){
				// Prevent adding rows in value-only mode
				if (options.value_only_mode) return;
				
				var filterList = container.find('.filter-list:not(.subconditions)'),
					filterListLength = filterList.find('.filter-row').length,
					$addRowBtn = $('#'+options.add_btn_id);
				if(filterListLength >= options.maxLimit) return;
				var createdOptions = filterList.append(createRow());
				if(options.show_empty_row) {
					if(options.avoid_empty_row_focus) {
						createdOptions.find('.filter-autosuggest').last().focus();
					}
				} else {
					createdOptions.find('.filter-autosuggest').last().focus();
				}
				if( options.maxLimit === (filterListLength +1) ) {
					$($addRowBtn).addClass('disable-add-button');
					$($addRowBtn).attr('title', I18n.t("js_translations.max_limit_conditions", {maxLimit: options.maxLimit}));
					
				}
			});

            // Add Sub Condition link
            container.on('click.conditionFilter', '.add-filter-row.subcondition', function(event){
                var subconditions = $(event.target).closest('.filter-row').find('.subconditions');
                subconditions
                    .append(createRow('subcondition', subconditions.is(':empty')))
                    .find('.filter-autosuggest').last().focus();
            });

			// Remove Condition icon
			container.on('click.conditionFilter', '.remove-filter-row', function(){
				if ($(this).attr('disabled')) return;
				var filterRow = $(this).closest('.filter-row'),
					$addRowBtn = $('#'+options.add_btn_id);
                if ($(this).hasClass('for-subcondition')) removeSubconditionCheckBox(filterRow.closest('.subconditions'));
				filterRow.remove();
				var filterRowLength= container.find('.filter-row').length;
        		if (options.show_empty_row &&  filterRowLength=== 0){
					$addRowBtn.trigger('click');
				}
				if(options.handle_unique_selection_btn && (options.fieldsJSON.length > $addRowBtn.siblings('.filter-component').find('.filter-selected[data-type="name"]').length)) {
					$addRowBtn.removeClass('hide');
				}
                container.trigger("cf.remove", options);
				if(filterRowLength < options.maxLimit) {
					$addRowBtn.removeClass('disable-add-button').removeAttr('data-original-title');
				}
			});

			container.on("show", '.datepicker-input', function(){
				$(".ranges .active").click();
				$(".ranges").hide();
		    });

		    container.on("hideCalendar", '.datepicker-input', function(){
				var elm = $(this);
				if(elm.val() != ''){
					elm.closest('.filter-selected').replaceWith(createItem({ "label": elm.val(), "name": 'date_range', "type": 'value', "dom_type": 'date'}));
				}
		    });

			container.on('click.conditionFilter', '.close-pill', function(e){
					e.stopPropagation();
					var filter = $(this).closest('.filter');
					
					// In value-only mode, prevent removing name and operator elements
					var parentSelected = $(this).parent('.filter-selected');
					var dataType = parentSelected.attr('data-type');
					if (options.value_only_mode && (dataType === 'name' || dataType === 'operator')) {
						return;
					}
					
					parentSelected.remove();
					handleSubconditionBlock(filter);
					if(options.hasMultiLevelValArray) {
						redisplayMultiLevelDropdownTrigger(filter)
					}
			});
			
			// events on popup element
			//adding options to selected column
			container.on('click.conditionFilter', '.add_option_btn', function (event) {
				event.preventDefault();
				var add_button = jQuery(this);
				var popup_element = add_button.closest(".popup-widget");
				var field_name = field_type === 'populate' ? popup_element.attr('id').replace('set_','') : popup_element.attr('id').replace('remove_','');
				var filter = popup_element.prev('.filter'),
				field_type = filter.find('.filter-selected:not(.hide)').eq(0).attr('value'),
				filter_selected = filter.find('> .filter-selected'),
				field_obj = getMultilevelData(filter_selected, filter).field_obj;
				popup_element.find("input[type='checkbox']:checked").each(function () {
					jQuery(this).prop({'checked': false })
					if (!(field_obj.nestedFields[field_name] !== undefined && field_type === 'remove')) {
						jQuery(this).prop({'disabled': false});
					}
					if ((add_button.attr('name')!== 'select-all') && (popup_element.find(".selected-list input[type='checkbox'][name='" + this.name + "']").length === 0)) {
						var li_elm = jQuery(this).closest('li').clone();
						li_elm.removeClass('hide');
						popup_element.find(".selected-list").append(li_elm);
						jQuery(this).prop({'disabled': false});
					}else if(jQuery(this).prop('disabled') && popup_element.find(".selected-list input[type='checkbox'][name='" + this.name + "']").length !== 0){
						popup_element.find(".selected-list input[type='checkbox'][name='" + this.name + "']").prop({'disabled': true});
						jQuery(this).prop({'disabled': false});
					}
				});
				popup_element.find("ul.selected-list").removeClass('hide');
			    popup_element.find(".remove_option_btn").removeClass('disabled');
				popup_element.find(".search-selected-options .options-search-input").prop("disabled", false);
				popup_element.find(".option-list .select-all-checkbox input").prop({'checked': false,'indeterminate': false});
				popup_element.find(".options-counter").hide();
			});
			
			//removing options to selected column
			container.on('click.conditionFilter', '.remove_option_btn', function (event) {
				event.preventDefault();
				var remove_button = jQuery(this);
				var popup_element = remove_button.closest(".popup-widget");
				popup_element.find(".selected-list input[type='checkbox']:checked").each(function () {
					if(this.name !== 'select-all'){
						jQuery(this).closest('li').remove();
					}
				});
				if(popup_element.find(".selected-list input[type='checkbox']").length === 1){
					popup_element.find("ul.selected-list").addClass('hide');
					popup_element.find(".remove_option_btn").addClass('disabled');
					popup_element.find(".search-selected-options .options-search-input").prop("disabled", true);
				}
				popup_element.find(".selected-list .select-all-checkbox input").prop({'checked': false,'indeterminate': false});
			});
			
			container.on("keydown.conditionFilter", ".options-search-input", function(event){
				if (event.keyCode === 13) {
					event.preventDefault();
				}
			});

			//search options inside element
			container.on("input.conditionFilter", ".options-search-input", _.debounce(function(){
				var input = jQuery(this),
					search_key = input.val(),
					popup_element = input.closest(".popup-widget"),
					class_name = input.closest('div').parent().find('ul').attr('class'),
					search_parent = input.parent(),
					list_element = popup_element.find("."+class_name),
					filter = popup_element.prev('.filter'),
					filter_selected = filter.find('> .filter-selected'),
				    field_obj = getMultilevelData(filter_selected, filter).field_obj;
				var elem = popup_element.find("." + class_name + " :checkbox").filter(function () {
					return (new RegExp(search_key, 'i')).test(jQuery(this).next().html());
				}); 
				if(search_key.length){
					search_parent.children(".popup-close-icon").show();
				}else{
					search_parent.children(".popup-close-icon").hide();
				}
				if (elem.val()) {
					elem.closest('li').removeClass('hide');
					list_element.find(":checkbox").not(elem).closest('li').addClass('hide');
					list_element.find("input[type='checkbox'][name='select-all']").closest('li').removeClass('hide');
					list_element.find('p.nope').remove();
				} else {
					if (list_element.find('p.nope').length === 0) {
						list_element.append($('<p class="nope" />').text(options.placeholders.not_found));
					}
					list_element.find(":checkbox").closest('li').addClass('hide');
				}
				var term = $.trim(search_key),
					filter = popup_element.prev(".filter"),
					field_type = filter.find('.filter-selected:not(.hide)').eq(0).attr('value');
				  var field_name = field_type === 'populate' ? popup_element.attr('id').replace('set_','') : popup_element.attr('id').replace('remove_','');
				  if(field_name === 'responder_id'){
					  field_name = 'agent'
				  }
				  if((_.include(options.searchable_fields, field_name) || field_obj.lookupFields[field_name]) && class_name === 'option-list'){
					  if (field_obj.lookupFields[field_name]) {
						var form = this.closest(".br_form");
					    var item_id = jQuery(form).find("#item-name").attr('data-id');
						searchLookupFieldOptions(list_element, field_name, term, item_id, field_obj.module_name);
					  } else {
						  searchAutocompleteFieldOptions(list_element, field_name, term);
					  }
					  list_element.find("li").remove();
					  popup_element.find(".options-counter").hide();
				  }
			}));

			// select all check box event
			container.on('change.conditionFilter', "input[type='checkbox'][name='select-all']", function () {
				var class_name = jQuery(this).closest('ul').attr('class'),
					popup_element = jQuery(this).closest(".popup-widget"),
					popup_column = popup_element.find("." + class_name),
					filter = popup_element.prev('.filter'),
					filter_selected = filter.find('> .filter-selected'),
					field_obj = getMultilevelData(filter_selected, filter).field_obj,
					field_selected = filter.find('input[name="value"]').val(),
					action_selected = filter.find('input[name="name"]').val(),
					checkbox_list = popup_column.find(":checkbox:not([name='select-all'])");
				
				if (this.checked) {
					popup_column.find(":checkbox:not([name='select-all'])").filter(function () {
						// visible elements based on search results
						if(!jQuery(this).closest('li').hasClass('hide')){
							var id = jQuery(this).attr('name');
							jQuery(this).prop('checked', true);
							if(field_obj.nestedFields[field_selected] !== undefined && id != 'select-all'){	
								selectNestedLevels(popup_column, checkbox_list, action_selected, id, true);
							}
						}
					});
					count = popup_column.find(".option-checkboxes:not([name='select-all']):checked").length;
					if (class_name == "option-list" && count > 0) {
						popup_element.find(".options-counter").text(count).show();
					}
				}else if (!this.indeterminate) {
					popup_column.find(":checkbox").filter(function () {
						var id = jQuery(this).attr('name');
						jQuery(this).prop('checked', false);
						if(field_obj.nestedFields[field_selected] !== undefined && id != 'select-all'){								
							selectNestedLevels(popup_column, checkbox_list, action_selected, id, false);
						}
					});
					popup_element.find(".options-counter").hide();
				}
			});

			// choice checkboxes
			container.on('change.conditionFilter', ".option-checkboxes:not([name='select-all'])", function () {
				var class_name = jQuery(this).closest('ul').attr('class'),
					popup_element = jQuery(this).closest(".popup-widget"),
					popup_column = popup_element.find("." + class_name),
					filter = popup_element.prev('.filter'),
					filter_selected = filter.find('> .filter-selected'),
					field_obj = getMultilevelData(filter_selected, filter).field_obj,
					field_selected = filter.find('input[name="value"]').val(),
					action_selected = filter.find('input[name="name"]').val(),
					checkbox_list = popup_column.find(":checkbox:not([name='select-all'])"),
					select_all_checkbox = popup_column.find("input[type='checkbox'][name='select-all']");
				
				if(field_obj.nestedFields[field_selected] !== undefined){
					var id = jQuery(this).attr('name');
					selectNestedLevels(popup_column, checkbox_list, action_selected, id, this.checked);
				}

				var count = popup_column.find(".option-checkboxes:not([name='select-all']):checked").length;
				if (class_name == "option-list" && count > 0) {
					popup_element.find(".options-counter").text(count).show();
				}
				if (!this.checked) {
					// handle "Select All" checkbox state
					if (select_all_checkbox.is(':checked')) {
						select_all_checkbox.prop({
							'checked': false,
							'indeterminate': true
						});
					}
					// reset count and "Select All" checkbox
					if (count === 0) {
						select_all_checkbox.prop({
							'checked': false,
							'indeterminate': false
						});
						popup_element.find(".options-counter").hide();
					}
				}
				if (this.checked) {
					// handle "Select All" checkbox state
					if (count === popup_column.find(".option-checkboxes:not([name='select-all'])").length) {
						select_all_checkbox.prop({
							'checked': true,
							'indeterminate': false
						});
					} else {
						select_all_checkbox.prop({
							'checked': false,
							'indeterminate': true
						});
					}
				}
			});

			// Clear options search
			container.on('click.conditionFilter', "span.popup-close-icon", function () {
				jQuery(this).prev().val("").trigger("input");
			});

            container.on('click.conditionFilter', '.l_placeholder', function(e){
                var $currentTarget = $(e.currentTarget);
                WF_UTILS && WF_UTILS.placeholderHandler($currentTarget);
            });
		}

		function handleAddBtnForUniqueSelection() {
			var $addRowBtn = $('#'+options.add_btn_id);
			if(options.fieldsJSON.length == $addRowBtn.siblings('.filter-component').find('.filter-selected[data-type="name"]').length) {
				$addRowBtn.addClass('hide');
			}
		}

		function populateSearchOptions(results, filter_dropdown, term, static_value, li, field_obj) {
			if (static_value.length !== 0) {
				filter_dropdown.find('ul').html(static_value);
				term = term.toUpperCase();
				var filter_li = filter_dropdown.find('li');
				filter_li.removeClass('hover');
				filter_li.each(function (i, elm) {
					var el_text = $(elm).text().trim();
					if (el_text.toUpperCase().indexOf(term) >= 0) {
						$(elm).removeClass('hide');
					} else {
						$(elm).addClass('hide');
					}
				});
				if (filter_dropdown.find('li:visible').length !== 0) {
					filter_dropdown.find('ul').html(filter_li);
				}
				else {
					filter_dropdown.find('ul').append('<p class="nope">' + options.placeholders.searching + '</p>');
				}
			}

			var existingValArr = getSelectedChoices(filter_dropdown.closest('.filter'));
			if (existingValArr.length) {
				results = results.filter(function (item) { return (existingValArr.indexOf(String(item.id)) === -1) });
			}
			if (results.length) {
				let choiceIdentifier = field_obj.choice_identifier || 'id';
				$.each(results, function () {
					if(options.constructOptionsWithModuleInfo) {
						li += options.constructOptionsWithModuleInfo(this, options, field_obj);
					} else {
						li += `<li name="${this.user_id || this[`${choiceIdentifier}`]}" >${this.name || this.value || this.text}</li>`;
					}
				});
				filter_dropdown.find('.nope').remove();

				if (static_value.length !== 0) {
					var search_result = (results.length >= 1 && filter_dropdown.find('li:visible').length !== 0) ? '<hr />' + li : li;
					filter_dropdown.find('ul').append(search_result);
				}
				else {
					filter_dropdown.find('ul').html(li);
				}
				filter_dropdown.find('li:visible').first().addClass('hover');
			}
			else {
				if (filter_dropdown.find('li:visible').length === 0) {
					filter_dropdown.find('.nope').text(options.placeholders.not_found);
				}
			}
		}

		function getFilterDropDownPosition(left_position){
			if (options.is_sidebar) {
				return left_position <= 230 ? left_position : 230;
			}
			return left_position;
		}

		function removeIdSuffix(str) {
			return str.replace(/_ids?$/, '');
		}

		function generateUrlParams(field_type, term) {
			var paramsData = {};
			if(field_type === 'physicalsubtype_id') {
				paramsData.advanced = `physicalsubtype CONTAINS ("${term}")`;
			} else if(field_type === 'type_id' || field_type === 'application_type_id' || field_type === 'asset_type_id') {
				paramsData.advanced = `name CONTAINS ("${term}")`;
			}
			return paramsData;
		}

		function searchAutocompleteFields(filter, filter_dropdown, field_type, term, static_value, field_data){
			filter_dropdown.find('ul').html('');
			// Departments and usage of departments in business rule search Expects ENCODED Characters
			if (field_type.includes('department')) {
				term = encodeURIComponent(term);
			}			
			var field_name, effectiveUrl = options.search_urls[field_type] + term;

			if(typeof options.construct_search_url === 'function')  {
				effectiveUrl = options.construct_search_url(field_type, term)
			} else {
				effectiveUrl = options.search_urls[field_type] + term
			}
			field_name = filter.find('> .filter-selected input[name="name"]').val();
			if (options.fieldsJSON) {
				var field_obj = _.find(options.fieldsJSON, function(field) { return field.name == field_name });
				var source_id = field_obj && field_obj.field_options && field_obj.field_options.source_id;

				if (source_id == '-1') {
					var bo_id = field_obj.field_options.custom_object_id;
					effectiveUrl = effectiveUrl + '&bo_id=' + bo_id;
				}
			}
			var paramsData = {};
			if (['requested_parent_catalog_item', 'requested_parent_catalog_category'].includes(field_type) || 
    (['responder_id', 'owner_id'].includes(field_type) && !options.isMspModule)) {
				var paramsData = {'workspace_id': options.meta_data.current_workspace_id };
			}
			if(D42Util.D42_SUB_TYPES.includes(field_type)) {
				effectiveUrl = options.search_urls[field_type];
				paramsData = generateUrlParams(field_type, term);
			}

			if(term.length > 0){
				filter_dropdown.find('ul').append('<p class="nope">'+options.placeholders.searching+'</p>');
				
				jQuery.ajax({
	        		url: effectiveUrl,
	        		type: 'GET',
	        		dataType: 'JSON',
	        		data: paramsData,
	        		success: function(res) {
						var result_key = field_data.result_key;
				    	var field_type_without_suffix = options.removeIdsSuffix ? removeIdSuffix(field_type) : field_type;
				    	var results = options.removeIdsSuffix 
    			    	? (res.results || res[field_type + 's'] || res[field_type_without_suffix + 's']) 
    			    	: (result_key && res[result_key] || res.results || res[field_type + 's'] || res);

						var li = '';

						if(options.searchableFieldsResultsKeyMap && options.searchableFieldsResultsKeyMap[field_type]){
							results = res[options.searchableFieldsResultsKeyMap[field_type]] || results;
						}
                		// show items if already present in choices
						populateSearchOptions(results, filter_dropdown, term, static_value, li, field_data);
                		
              		}
	        	});
			}
      		else{
        		if(static_value.length !== 0){
          			var li = '<hr />';
          			filter_dropdown.find('ul').html(static_value).append(searchPlaceholder(li));
        		}
        		else{
          			var li = '';
          			filter_dropdown.find('ul').html(searchPlaceholder(li));
        		}
      		}
    	}

    	function getRequestObj(term, field_name, item_id, module_name, parent_mod){
    		var data = { q: term, field_name: field_name, module: module_name };
    		if(module_name === 'service_request') {
				if(options.meta_data.lookupFieldsOptions && options.meta_data.lookupFieldsOptions[field_name] && D42Util.INVENTORY_DATA_SOURCES.includes(options.meta_data.lookupFieldsOptions[field_name].data_source)) {
					var conditions = JSON.parse(options.meta_data.lookupFieldsOptions[field_name].conditions).agent;
					return {
						advanced: D42Util.buildD42Query(term, options.meta_data.lookupFieldsOptions[field_name].data_source, conditions)
					};
				} else {
					data['item_id'] = item_id;
    				data['module'] = 'service_catalog';
				}
    		}
    		else if(module_name === 'current_entity'){
    		    if(item_id){
    		       data['item_id'] = item_id;
    			   data['module'] = 'service_catalog';
    		    } else if(parent_mod ==  'change') {
                    data['module'] = 'change';
                }
    		    else
    		    	data['module'] = 'ticket';
    		}
			// departments, all users, requesters, agents
			if(options.isMspModule){
				var belongs_to_workspace_fields = ['all_users', 'requesters'];
				var workspace_fields = ['departments', 'locations'];
				if(window.global_workspace) {
					data['include_workspace'] = true;
				} else {
					if(belongs_to_workspace_fields.includes(options.meta_data.lookupFields[field_name])){
						data['belongs_to_workspace_id'] = options.meta_data.current_workspace_id;
					} else if(workspace_fields.includes(options.meta_data.lookupFields[field_name])){
						data['workspace_id'] = options.meta_data.current_workspace_id;
					}
				}
			} else{
				data['workspace_id'] = options.meta_data.current_workspace_id;
			}
    		return data;
    	}

		function getRequestUrl(field_name, module_name) {
			var isD42Association = options.meta_data.lookupFieldsOptions && options.meta_data.lookupFieldsOptions[field_name] && D42Util.INVENTORY_DATA_SOURCES.includes(options.meta_data.lookupFieldsOptions[field_name].data_source);
			if(module_name === 'service_request' && isD42Association) {
				return options.meta_data.lookupFieldsOptions[field_name].link;
			} else {
				return '/lookup_choices';
			}
		}
    	
		function autocompleteLookup(filter, filter_dropdown, field_obj, item_id, term, static_value, parent_mod) {
			filter_dropdown.find('ul').html('');
			var url = getRequestUrl(field_obj.name, field_obj.module_name);
			var data = getRequestObj(term, field_obj.name, item_id, field_obj.module_name, parent_mod);
			if (term.length > 0) {
				filter_dropdown.find('ul').append('<p class="nope">' + options.placeholders.searching + '</p>');
				jQuery.ajax({
					url,
					type: 'GET',
					data: data,
					success: function (res) {
						var results = (res.results || res[field_type + 's'] || res), li = '';

						if(options.searchableFieldsResultsKeyMap && options.searchableFieldsResultsKeyMap[field_type]){
							results = res[options.searchableFieldsResultsKeyMap[field_type]] || results;
						}

						// show items if already present in choices
						populateSearchOptions(results, filter_dropdown, term, static_value, li, field_obj);
					}
				});
			}else{
        		if(static_value.length !== 0){
          			var li = '<hr />';
          			filter_dropdown.find('ul').html(static_value).append(searchPlaceholder(li));
        		}
        		else{
          			var li = '';
          			filter_dropdown.find('ul').html(searchPlaceholder(li));
        		}
      		}
	
		}

		// search lookup for populate and remove actions
		function searchAutocompleteFieldOptions(options_list,field_name,term){
			if(term.length){
				options_list.closest('.opwidget-column').find(".options-search .loader_img").show();
			}
			var paramsData = {};
			if((field_name == 'agent') && options.meta_data){
				var paramsData = {'workspace_id': options.meta_data.current_workspace_id };
			}
			if (field_name.includes('department')){
				term = encodeURIComponent(term);
			}
			if(term.length > 0){
				jQuery.ajax({
	        		url: options.search_urls[field_name] + term,
	        		type: 'GET',
	        		dataType: 'JSON',
	        		data: paramsData,
	        		success: function(res){
						options_list.closest('.opwidget-column').find(".options-search .loader_img").hide();
						res_options = res.results;
						if(!_.isEmpty(res_options) && options_list.find("input[name = 'select-all']").length === 0)
						{
							options_list.append("<li><label class = 'select-all-checkbox'><input type='checkbox' class='option-checkboxes' name='select-all' />   <span class='content'>"+I18n.t('js_translations.change_windows.select_all')+"</span></label> </li>");
							options_list.find('p.nope').remove();
						} else if (_.isEmpty(res_options)) {
							if (options_list.find('p.nope').length === 0) {
								options_list.append($('<p class="nope" />').text(options.placeholders.not_found));
							}
						}
						for(var i = 0; i < res_options.length;i++ ){
							var id = field_name === 'agent' ? "user_id" : "id";
							if(options_list.find("input[name ="+ res_options[i][id]+"]").length === 0){
								options_list.append("<li><label><input type='checkbox' class='option-checkboxes' name="+res_options[i][id]+" />   <span class='content'>"+(res_options[i].value || res_options[i].text)+"</span></label> </li>");
							}
						}
					}
	        	});
			}
    	}

		function searchLookupFieldOptions(options_list,field_name,term,item_id,module_name){
			if(term.length){
				options_list.closest('.opwidget-column').find(".options-search .loader_img").show();
			}
			var url = getRequestUrl(field_name, module_name);
			var data = getRequestObj(term, field_name, item_id, module_name);
			if (term.length > 0) {
				jQuery.ajax({
					url,
					type: 'GET',
					data: data,
					success: function (res) {
						options_list.closest('.opwidget-column').find(".options-search .loader_img").hide();
						res_options = res.results;
						if(!_.isEmpty(res_options) && options_list.find("input[name = 'select-all']").length === 0)
						{
							options_list.append("<li><label class = 'select-all-checkbox'><input type='checkbox' class='option-checkboxes' name='select-all' />   <span class='content'>"+I18n.t('js_translations.change_windows.select_all')+"</span></label> </li>");
							options_list.find('p.nope').remove();
						} else if (_.isEmpty(res_options)) {
							if (options_list.find('p.nope').length === 0) {
								options_list.append($('<p class="nope" />').text(options.placeholders.not_found));
							}
						}
						for(var i = 0; i < res_options.length;i++ ){
							var id = field_name === 'agent' ? "user_id" : "id";
							if(options_list.find("input[name ="+ res_options[i][id]+"]").length === 0){
								options_list.append("<li><label><input type='checkbox' class='option-checkboxes' name="+res_options[i][id]+" />   <span class='content'>"+(res_options[i].value || res_options[i].text)+"</span></label> </li>");
							}
						}
					}
	        	});
			}
    	}

		function validateFilters(){
			container.find('.error').removeClass('error')
        					.end().find('.filter-error').remove();

        	container.find('.filter-row').each(function(){
        		var filter_row = $(this),
					filter_dom = filter_row.find('.dom-value-input'),
					filter_tags = filter_row.find('input.multi-text-tags'),
					tagVal = filter_row.find('input.has-word'),
        			filter_date = filter_row.find('input[value="date_range"]'),
        			filter_operator = filter_row.find('input[name="operator"]'),
        			has_no_value_operators = (options.no_value_ops_list.indexOf(filter_operator.val()) != -1);
        		
        		if((filter_dom.length && $.trim(filter_dom.val()) == '') ||
					(_.include(options.tags_operators, filter_operator.val()) && tagVal.val() === '') ||
					filter_tags.length && filter_row.find('input[name="value"]').length == 1 ||
					(filter_dom.length == 0 && (has_no_value_operators ? checkEmptyValueRows(filter_row) : (filter_row.find('input[name="value"]').length == 0 && filter_row.find('.event_nested_field').length == 0))) ||
        			(filter_date.length && (filter_date.attr('date-range') == undefined || filter_date.attr('date-range') == ''))|| checkOptionsPopup(filter_row) || checkSelectDateRange(filter_row)){
        			showFilterError(filter_row.find('.filter'), 'incomplete_field');
        		}
        	});
        	return !container.find('.error').length;
		}

		function checkEmptyValueRows(filter_row){
			var operatorRow = filter_row.find('input[name="operator"]');
			return ((filter_row.find('input[name="name"]').length == 0 || operatorRow.length == 0) || (options.multiSelectOps_list.indexOf(operatorRow.val()) !== -1) && filter_row.find('input[name="value"]').length == 0)
		}
		function checkOptionsPopup(filter_row){
			var field_name = filter_row.find('input[name="name"]').val(); 
			if(field_name === 'populate' || field_name === 'remove'){
				return filter_row.find("ul.selected-list").hasClass('hide');
			}
			return false;
		}

		function checkSelectDateRange(filter_row){
			var filterSelectDate = filter_row.find('input[value="select_date"]');
			if(filterSelectDate.length == 0){
				return false;
			}
			var dateRange = filterSelectDate.attr('date-range');
			return  dateRange == undefined || dateRange == '';
		}

		function getIdValue(id) {
			if (isNaN(id)) return id;
			return parseInt(id);
		}

        // construct hash data for nested populate and remove options
		function constructNestedOptions(ids, selected_options) {
			var hash = {};
			for (var k = 0; k < ids.length; k++) {
				var temp = {};
				temp.display_id = getIdValue(ids[k]);
				temp.nested_options = [];
				if (k === 0) {
					hash = temp;
				} else if (k === 1) {
					hash.nested_options.push(temp);
				} else if (k === 2) {
					hash.nested_options[0].nested_options.push(temp);
				}
			}
			selected_options.push(hash);
			return selected_options;
		}

		function searchNestedOptions(selected_options, ids) {
			var ids_list = _.pluck(selected_options, 'display_id');
			if (!_.include(ids_list, getIdValue(ids[0]))) {
				selected_options = constructNestedOptions(ids, selected_options);
			} else if (!_.isEmpty(ids)) {
				for (var i = 0; i < selected_options.length; i++) {
					if (selected_options[i].display_id === getIdValue(ids[0])) {
						var temp = _.pluck(selected_options[i].nested_options, 'display_id');
						if (!_.isEmpty(ids.shift())) {
							if (_.include(temp, getIdValue(ids[0]))) {
								selected_options[i].nested_options = searchNestedOptions(selected_options[i].nested_options, ids);
							} else {
								selected_options[i].nested_options = constructNestedOptions(ids, selected_options[i].nested_options);
							};
						}
					}
				}
			}
			return selected_options;
		}

		function getFiltersData(options, settings){
			var output = [];
			if(settings.skip_validation || validateFilters()){
				container.find('.filter-row').each(function(){
					var row = $(this),
						nested_field = row.find('.event_nested_field'),
						multilevel_data = getMultilevelData(row.find('.filter-selected'), row.find('.filter')),
						field_name = row.find('input[name="name"]').val(),
						field_obj = multilevel_data.field_obj,
						hasMultiSelectSupport = (multilevel_data && multilevel_data.field_obj && multilevel_data.field_obj.dom_type == "no_operator_multiselect") || isMultiselectOperator(row);

					if(nested_field.length){
						var field_type = (field_name == 'category') ? 'default_category' : 'nested_field';
						var nested_rules = nested_field.find('input[name="nested_rules"]').val();
                        var obj = {
								"name": field_name,
								"operator": options.ops_list['nestedlist'][0],
								"field_type": field_type,
								"value": nested_field.find('select').eq(0).val(),
								"rule_type":"nested_rule",
								"nested_rules": nested_rules && JSON.parse(nested_rules)
							};
                        var $select = nested_field.find('select').eq(0),
                            $selectOption = $select.find('option[value="'+ $select.val() +'"]');
                        
                        if($selectOption.length) {
                            obj["parent_value"] = $selectOption.attr("parent_value");
                            obj["item_id"] = $selectOption.attr("item_id");
                            obj["field_id"] = $selectOption.attr("field_id");
                            obj["nested_label"] = $selectOption.text();
                        }

                        if(options.get_workspace_id){
                        	obj['workspace_id'] = field_obj.workspace_id;
                        }
                        
						// this condition will be used when options is having mutlilevel fields like ticket_fields, requester_fields 
						if (options.multilevel_nested_field){
							obj.value = value_id_mapper.category[obj.value] || obj.value;
							selected_field_type = parent_field_mapper[nested_field.find('select').eq(0).val()];
							if(selected_field_type){
								obj.parent_value = selected_field_type;
							}
							if (obj.nested_rules.length > 0 && field_obj.meta){
								obj.nested_rules[0].column_name = field_obj.meta.dep_dd_name.level2;
                                if(obj.nested_rules[1])
								    obj.nested_rules[1].column_name = field_obj.meta.dep_dd_name.level3;
							}
							
						}
						else if (options.get_column_name){
							obj.nested_rules[0].column_name = (field_obj.column_data && field_obj.column_data[0]) || field_obj.column_name || 'sub_category';
                            if(obj.nested_rules[1])
                                obj.nested_rules[1].column_name = (field_obj.column_data && field_obj.column_data[1]) || field_obj.column_name || 'item_category';
						}
					}
					else{
						var name = (field_obj.field_type == 'custom_multi_select_dropdown' && (field_obj.column_name.startsWith('mscf_') || field_obj.column_name.startsWith('gf_mscf_'))) ? field_obj.column_name : field_name;
                        var obj = { 'name': name };
						var item_value = row.find('.filter-selected [name="value"]');

						if(multilevel_data.multilevel_key){ // send parent_name param for multilevel LHS
							obj.parent_name = multilevel_data.multilevel_key;
						}
						var item_value = row.find('.filter:first').find('.filter-selected [name="value"]'),
							item_id = item_value.parent().attr('item_id'), // used in sr cust fields
							field_id = item_value.parent().attr('field_id'); // used in sr cust fields
                        
                        if(field_obj.field_type == 'custom_multi_select_dropdown'){
                            obj.getter = 'multi_select_fields';
                        }
						if(_.include(options.lookup_fields, field_obj.field_type)){
							obj.data_source = field_obj.data_source;
							if (field_obj.field_type == 'custom_lookup'){
								obj.getter = 'lookup_fields';
							} else if (field_obj.field_type == 'custom_multi_lookup'){
								obj.getter = 'multi_select_fields';
							}
							if (field_obj.prefered_ff_col !== undefined){
								obj.name = field_obj.prefered_ff_col;
							}
						}
						if(settings.fieldsJSON[0].name === 'service_request'){
							obj.field_type = field_obj.field_type;
						}
						if(field_obj && field_obj.field_type == 'custom_checkbox'){
							obj.operator = item_value.val();
						}
						else{
							obj.operator = row.find('.filter-selected input[name="operator"]').val() || null;

							var multilevel_value = item_value.parent().attr('multilevel_key');

							if(multilevel_value != undefined && multilevel_value != ""){
								obj.parent_value = multilevel_value; // send parent_value param for multilevel RHS
							}

							if(options.no_value_ops_list.indexOf(obj.operator) == -1){
								// multiselect values
								if(item_value.length >= 1 && hasMultiSelectSupport){
									obj.value = [];
									$.each(item_value, function(key,val){
										if(field_obj.field_type === 'multi_tags') {
											if(!$(val).hasClass('multi-text-tags')) {
												obj.value.push($(val).attr('value'));
											}
										} else {
											obj.value.push(escape_tags($(val).attr('value')));
										}
									});
								} else {
									obj.value = escape_tags(item_value.val()); //escaping tags to match backend sanitised values
								}
							}
							if(field_obj.field_type === "custom_date" || field_obj.field_type === "default_planned_start_date" || field_obj.field_type === 'default_planned_end_date' || field_obj.type === 'DATE'|| field_obj.type === 'DATE_TIME'){
								selected_value = row.find('.filter-selected[data-type="value"]');
								if (obj.value == 'date_range' || obj.value == 'select_date') {
									obj.value = item_value.attr('date-range') || '';
									// is_in_the_range needs array of values
									if (obj.operator == "is_in_the_range") {
										obj.value = obj.value.split(" - ");
									}
								}else if(obj.value && selected_value.attr("multilevel_key") && field_obj.type !== 'DATE' && field_obj.type !== 'DATE_TIME'){
									obj.value = selected_value.attr("multilevel_key")+"."+obj.value;
									obj.placeholder = "true";
								}
							}					

							if (settings.captureAutocompleteText && settings.searchable_fields.indexOf(field_name) !== -1) {
								if(item_value.length && hasMultiSelectSupport && settings.isLookupFilterMultiSelect){
									obj.multi_values = [];
									$.each(item_value, function(key,val){
										obj.multi_values.push({id: $(val).attr('value'), name: $(val).parent().text()});
									});
								}
								else {
									obj.display_name = item_value.parent().text();
								}
							}
							if( field_obj.field_type === "text_with_list" && _.include(options.tags_operators, obj.operator)) {
								obj.value = obj.value.split(",");
							}
						}
						// Send field_type value if custom field
						if(field_obj && field_obj.field_type && (field_obj.field_type).indexOf('custom') != -1){
							obj.field_type = field_obj.field_type;
						}
						else if(field_obj && obj.value != "requested_catalog_items" && field_obj.meta && field_obj.meta.is_custom === true && 
							field_obj.field_options && (field_obj.field_options.field_type === '2' || field_obj.field_options.field_type === '1')){
							obj.field_type = 'custom_dropdown';
						}
						if (field_name == 'populate' || field_name == 'remove') {
							var temp = [];
							temp.push(obj.value);
							obj.value = temp;
							selected_options = [];
							var popup_element = row.find(".popup-widget");
							if(field_obj.lookupFields && field_obj.lookupFields[obj.value]){
								obj.data_source = field_obj.lookupFields[obj.value];
							}
							if(!popup_element.find("ul.selected-list").hasClass('hide')){
								popup_element.find(".selected-list input[type='checkbox']").each(function () {
									if(this.name !== 'select-all'){
										if(field_obj.nestedFields[obj.value[0]] !== undefined && !jQuery(this).prop('disabled')){
											var ids = this.name.split(',');
											obj.nested_levels = field_obj.nestedFields[obj.value[0]];
											selected_options = searchNestedOptions(selected_options,ids);
										} else if(field_obj.nestedFields[obj.value[0]] === undefined) {
											if(!isNaN(this.name)){
												selected_options.push(parseInt(this.name));
											}else{
												selected_options.push(this.name);
											}
										}
									}
								});
							}	
							obj.values = selected_options;
						}
					}
					if(options.get_column_name){
						obj.column_name = field_obj.column_name || field_obj.name;
					}

                    if(options.get_workspace_id){
                    	obj['workspace_id'] = field_obj.workspace_id;
                    }

					// lookup related code
					if(options.get_lookup_name === true && obj.parent_value === undefined || field_obj.lookup_type === 'locations'){
						obj.lookup_type = field_obj.lookup_type;
					}

                    // Set field_type for nested field for SLA
                    if(options.get_field_type && field_obj.field_type && (field_obj.field_type == 'default_category' || field_obj.field_type == 'nested_field')){
                        obj.field_type = field_obj.field_type;
                    }

					// SR custom fields related code
					if(obj.parent_value === 'service_request_fields' && obj.value != "requested_catalog_items" && obj.value != "requested_for" && field_obj.lookup_type != undefined){
						obj.field_type = 'sr_custom';
					}
					// if (options.srCustFields === true && item_id !== undefined && field_id !== undefined){
					if (item_id !== undefined && field_id !== undefined){
						obj.item_id = item_id;
						obj.field_id = field_id;
					}
                    // handle subcondition_data
                    if ($(this).closest('.filter-list').hasClass('subconditions')) {
                        var condition = output[output.length - 1];
                        obj.evaluate_on = condition.parent_name;
                        var operator = $(this).closest('.filter-list').find('.checkbox').is(':checked') ? 'any':'all';
                        if (!condition.subcondition_data) {
                            condition.subcondition_data = {};
                            condition.subcondition_data[operator] = [obj];
                        } else {
                            condition.subcondition_data[operator].push(obj);
                        }
                    } else {
                        output.push(obj);
                    }
				});
			}
			return output;
		}

		function setNestedFieldsData(filter_list, filter, field, row_data, index){
			filter.before(createItem({ "label": field.label, "name": row_data.name, "type": 'name'}));
			if(field.field_type != 'no_operator') {
				filter.before(createItem({ "label": options.ops_list.nestedlist[0], "name": options.ops_list.nestedlist[0], "type": 'operator'}));
			}
	
			var data = _.find(options.fieldsJSON, function(obj) { return obj.name == row_data.name }),
				tree = new NestedField(data.choices),
				opts = {},
				filter_row = filter_list.find('.filter-row').eq(index);
			
			if(!data.nested_fields.hasOwnProperty('subcategory')){
				data.nested_fields = {
								  "subcategory": {
								    "name": row_data.nested_rules[0].name,
								    "label": row_data.nested_rules[0].value
								  },
								  "items": {
								    "name": row_data.nested_rules[1] && row_data.nested_rules[1].name,
								    "label": row_data.nested_rules[1] && row_data.nested_rules[1].value
								  }
								};
			}

			opts = { category_name: row_data.name, initData: { value: row_data.value, nested_rules: row_data.nested_rules }, 
						nested_fields: data.nested_fields, type: 'filter' };
			
			filter_row.append(nestedFieldWrapper());
			filter_row.find('.nested_field').nestedselect(tree, opts, 'value', '');
			if(field.field_type == 'no_operator') {
				//check if already save nested field values are exist in the options.
				checkSavedNestedFieldsData(data, row_data, filter);
			}
		}

		function checkSavedNestedFieldsData(data, row_data, filter) {
			var savedCategoryAndSubCategoryValueDoesNotExist = true, savedItemDoesNotExist = true;
			$.each(data.choices, function(i, category){
				if(category[0] == row_data.value) {
					$.each(category[2], function(i, subCategory){
						if(subCategory[0] == row_data.nested_rules[0].value) {
							savedCategoryAndSubCategoryValueDoesNotExist = false;
							if(row_data.nested_rules[1]) {
								$.each(subCategory[2], function(i, item){
									if(item[0] == row_data.nested_rules[1].value) {
										savedItemDoesNotExist = false;
										return false;
									}
								});
							}
							return false;
						}
					});
					return false;
				}
			});
			if(savedCategoryAndSubCategoryValueDoesNotExist || (row_data.nested_rules[1] && savedItemDoesNotExist)) {
				showFilterError($(filter).parent('.filter'), 'invalid_filter');
			}
		}

		function setMultilevelNestedFieldsData(filter_list, filter, field, row_data, index){
			filter.before(createItem({ "label": field.label, "name": row_data.name, "type": 'name'}));
			filter.before(createItem({ "label": options.ops_list.choicelist[0], "name": options.ops_list.choicelist[0], "type": 'operator'}));
			
			var data = _.find(options.fieldsJSON, function(obj) { return obj.name == row_data.name }),
				tree = new MultilevelNestedField(data.choices, data.nested_choices, data.meta),
				opts = {},
				filter_row = filter_list.find('.filter-row').eq(index);

			if(row_data.nested_rules.length > 0 && (!data.nested_fields  || !data.nested_fields.hasOwnProperty('subcategory'))){
				data.nested_fields = {}
				data.nested_fields =  {
								  "subcategory": {
								    "name": row_data.nested_rules[0].name,
								    "label": id_value_mapper.sub_category[row_data.nested_rules[0].value] || ""
								  },
								  "items": {
								    "name": row_data.nested_rules[1] && row_data.nested_rules[1].name,
								    "label": row_data.nested_rules[1] && id_value_mapper.item_category[row_data.nested_rules[1].value] || ""
								  }
								};
			}
			opts = { category_name: row_data.name, node_type: context.ruletype, initData: { value: (row_data.value), nested_rules: row_data.nested_rules, parent_value: id_value_mapper.field_mapper[row_data.parent_value], additionalData: row_data }, 
						nested_fields: data.nested_fields, type: 'filter', handleNoChildFirstCategory: true };
			
			filter_row.append(nestedFieldWrapper());
			filter_row.find('.nested_field').multilevel_nestedselect(tree, opts, 'value', '');
		}

		function reConstructNestedOptions(nestedOptions, operator){
			var list = [];
			nestedOptions.each (function(level_1){
				if(operator === 'populate' || (operator === 'remove' && _.isEmpty(level_1.nested_options))){
					list.push(level_1.display_id+"");
				}
				if(level_1.nested_options && !_.isEmpty(level_1.nested_options)){
					level_1.nested_options.each (function(level_2){
						if(operator === 'populate' || (operator === 'remove' && _.isEmpty(level_2.nested_options))){
							list.push([level_1.display_id,level_2.display_id].join(","));
						}
						if(level_2.nested_options && !_.isEmpty(level_2.nested_options)){
							level_2.nested_options.each (function(level_3){
									list.push([level_1.display_id,level_2.display_id,level_3.display_id].join(","));
							});		
						}
					});
				}
			});
			return list;
		}

        // Set  data for nested populate and remove actions in filter
		function setDropdownchoices(options, filter_list, filter, field, row_data, index) {
			filter.before(createItem({ "label": field.label, "name": row_data.name, "type": 'name'}));
			var operator = row_data.name === 'populate' ? 'for' : 'from';
			var field_name = row_data.value[0];
			filter.before(createItem({ "label": options.ops_text[operator], "name": row_data.operator, "type": 'operator'}));
			var field_label = options.hasMultiLevelValArray? 
				field.choices.choices[0].choices[field_name]: 
				field.choices[field_name]
			if (field_label) {
				if(options.hasMultiLevelValArray) { 
					renderMultipleMultiLevelFieldPill (field, row_data.parent_value, row_data.value, field.dom_type, filter, createItem)
				} else {
					filter.before(createItem({ "label": field_label, "name": field_name, "type": 'value', "dom_type": field.dom_type, "multilevel_key": false, "isMultiselectValue": false}));
				}
				var data = {};
				var selected_options_hash = {};
				var option_altered = false;
				var nested_keys = [];
				if (row_data.values && _.isObject(row_data.values[0])) {
					ids_list = [];
					ids_list = reConstructNestedOptions(row_data.values, row_data.name);
					if(row_data.name === 'remove'){
						// field.options[nested_field] has each options with ids as string of all level ids {"41": hardware"},{"41,42": hardware > computer}, {"41,42,43": hardware > computer > mac}
						// Getting dependent options to populate in config
						// ids_list = "41" keys = "41,42", "41,42,43"
						$.each(ids_list, function(id,value){
							var keys = Object.keys(field.options[field_name] || {}).filter(function (item) {
								return (item !== value &&
									_.every(value.split(','), function (x) {
										return _.contains(item.split(','), x);
									}));
									// checking if item.split(',') is subarray of value.split(',')
							});
							nested_keys = nested_keys.concat(keys);
							ids_list = ids_list.concat(keys);
						});
						ids_list = jQuery.unique(ids_list);
						nested_keys = jQuery.unique(nested_keys);
					}
				} else {
					ids_list = row_data.values;
				}
				if (ids_list) {
					$.each(ids_list, function () {
						if (field.options[field_name][this]) {
							selected_options_hash[this] = field.options[field_name][this];
						} else if ((options.meta_data.lookupFields && options.meta_data.lookupFields[field_name] || field_name === 'department_id')) {
							if(options.meta_data[field_name] && options.meta_data[field_name][this]){
								selected_options_hash[this] = options.meta_data[field_name][this];
							} else if(options.meta_data.lookupFields && options.meta_data.lookupFields[field_name]){
								var data_source = options.meta_data.lookupFields[field_name];
								if (data_source) {
									selected_options_hash[this] = options.meta_data[data_source][this];
								}
							}
						} else {
							option_altered = true;
						}
					});
				}
				data.choice_options = field.options[field_name];
				$.each(data.choice_options, function(key, value){
					data.choice_options[key] = unescapeHtml(DOMPurify.sanitize(value, {ALLOWED_ATTR: []}))//to ensure double quotes doesn't break the val attr
				});
				if (field_name === 'responder_id' || field_name === 'department_id') {
					data.choice_options = {};
				}
				data.selected_options = selected_options_hash;
				data.field_name = field_label;
				var popup_template = HBSUtils.getTemplate('filter-component/popup');
				var id_name = getPopupIdprefix(row_data.name, field_name);
				filter.closest(".filter-row").append('<div class ="popup-widget pull-left" id =' + id_name + '></div>');
				var popup_element = filter.parent(".filter").next('.popup-widget');
				new HBSComponent({
					el: popup_element,
					compiledTemplateFn: popup_template,
					data: data,
				});
				if (_.isEmpty(selected_options_hash) || option_altered) {
					showFilterError(filter, 'invalid_filter');
				}
				if(!_.isEmpty(nested_keys)){
					nested_keys.each(function(id){
					popup_element.find("ul.selected-list").find("input[name='"+id+"']").prop({'disabled': true});
				});} 
				if (!_.isEmpty(selected_options_hash)) {
					popup_element.find("ul.selected-list").removeClass('hide');
					popup_element.find(".remove_option_btn").removeClass('disabled');
					popup_element.find(".search-selected-options .options-search-input").prop("disabled", false);
				}
				if (field_name === 'responder_id' || field_name === 'department_id' || (options.meta_data && options.meta_data.lookupFields && options.meta_data.lookupFields[field_name])) {
					popup_element.find("ul.option-list").find("input[type=checkbox]").closest('li').remove();
				}
			} else {
				showFilterError(filter, 'invalid_filter');
			}
		}

		function labelNormalization(savedValue) {
			if (typeof savedValue === 'string' || savedValue instanceof String) {
				return unescapeHtml(DOMPurify.sanitize(savedValue, {ALLOWED_ATTR: []}));
			}
			return savedValue;
        }

        function fillConditionData(data) {
            var row_data = data.condition,
                filter = data.filter,
                filter_input = data.input,
                field = data.field,
                row_parent_name = data.parent.name,
                row_parent_value = data.parent.value,
                hasMultiselectSupport = data.hasMultiselectSupport;

            $.each(row_data, function(key, val){
                var isValArray = _.isArray(val),
                    field_data = _.find(field.choices, function(obj){ return obj.name == row_data.name; });
                var isMultiLevelCheckBox = (field.multilevel && field_data && field_data.field_type == 'custom_checkbox');
                if(key == 'name'){
                    if(field.field_type == 'custom_checkbox'){ // Set 'is' as operator
						filter_input.before(createItem({ "label": field.label, "name": val, "type": key}));
						filter_input.before(createItem({ "label": options.ops_list.checkbox[0], "name": options.ops_list.checkbox[0], "type": 'operator'}));
                    }
                    else{
                        if(row_parent_name){ // has parent_name
                            var child_name = val,
                                child_obj = _.find(field.choices, function(obj){ return obj.name == child_name; });

                            if(!child_obj){
                                showFilterError(filter, 'invalid_filter');
                                return false;
                            }
                            filter_input.before(createItem({ "label": field.label+'.'+child_obj.label, "name": child_name, "type": key, "dom_type": false, "multilevel_key": row_parent_name}));
                            if(child_obj.field_type == 'custom_checkbox'){
								filter_input.before(createItem({ "label": options.ops_list.checkbox[0], "name": options.ops_list.checkbox[0], "type": 'operator'}));
                            }
                        }
                        else{
                            if(val === null){ //re-initialise with non validated get data (incomplete fields) - agents form page
                               
                              filter_input.removeClass('prevent').find('.filter-autosuggest').attr('placeholder', options.placeholders.default);
                            }
                            else{
                                filter_input.before(createItem({ "label": field.label, "name": val, "type": key})); // ('Priority', 'priority', 'name')
                            }
                        }
                    }
                }
                else if(key == 'operator' && (field.dom_type != 'no_operator') && field.field_type != 'custom_checkbox' && !isMultiLevelCheckBox){
                    if(val === null){

                        filter_input.removeClass('prevent').find('.filter-autosuggest').attr('placeholder', options.placeholders.default);
                    }
                    else{
						filter_input.before(createItem({ "label": options.ops_text[val], "name": val, "type": key })); // ('is not', 'is_not', 'operator')
                    }
                }
                else if(key == 'value' && options.no_value_ops_list.indexOf(row_data.operator) != -1){
                    return;
                }
                else if(key == 'value' && !row_parent_name && !row_parent_value && isMultiselectOperator(filter)) {
                    // This section is for multiselect option
                    var choice, hasChoice = false;
                    try {
                        if( typeof(val) === 'undefined'){

                            filter_input.removeClass('prevent').find('.filter-autosuggest').attr('placeholder', options.placeholders.default);
                        }
                        else{
                            //Searchable fields
                            if((options.searchable_fields.indexOf(field.name) != -1 || options.searchable_fields.indexOf(field.data_source)) != -1 && !_.include(options.lookup_fields, field.field_type) ){
                                var metaObj;
                                jQuery.each(val, function(i,id){
                                    metaObj =  _.find(options.meta_data[field.name], function(item){ return item.id == id });
                                    if(metaObj){ //Checking if entry is present in meta data before accessing values from it
                                        filter_input.before(createItem({ "label": metaObj.name, "name": id, "type": 'value', "dom_type": field.dom_type, "multilevel_key": false, "isMultiselectValue": hasMultiselectSupport })); 
                                        hasChoice = true;
                                    }
                                });
                            }
                            else{
                                jQuery.each(val, function(k,v){
                                    if(field.field_type == "custom_multi_select_dropdown" && (field.column_name.startsWith('mscf_') || field.column_name.startsWith('gf_mscf_'))){
                                        choice = field.choices[v];
                                    }
                                    else if(field && _.include(options.lookup_fields, field.field_type) && (options.meta_data[field.name] || (options.meta_data.lookupFields && options.meta_data.lookupFields[field.name]))){
                                        // populating multilookup fields
                                        choice = getLookupField(options, field, v)
                                    }
                                    else{
                                        choice = _.find(field.choices, function(choice){ return choice.id === v });
                                        choice = choice ? choice.name : field.choices[v];
                                    }
                                    if(choice != undefined || field.field_type === 'multi_tags') {
                                        if(field.field_type === 'multi_tags') {
											if (v != '') {
												filter_input.before(createItem({ "label": v, "name": v, "type": 'value', "dom_type": false, "multilevel_key": false, "isMultiselectValue": hasMultiselectSupport }));
											}
                                        } else {
                                            filter_input.before(createItem({ "label": choice, "name": v, "type": 'value', "dom_type": field.dom_type, "multilevel_key": false, "isMultiselectValue": hasMultiselectSupport })); // ('Low', '3', 'value', 'choicelist')
                                        }
                                        hasChoice = true;
                                    }
                                });
                            }
                            
                            //No choice to display - Could have been removed from the groups list - agent form
                            if(!hasChoice){
                                filter_input.removeClass('prevent').find('.filter-autosuggest').attr('placeholder', options.placeholders.default);
                            }
                        }
                    }
                    catch(error) {
                        console.log(error);
                    }
                }
                else if((key == 'value' && !isMultiLevelCheckBox) || (key == 'operator' && field.field_type == 'custom_checkbox') || (key == 'operator' && isMultiLevelCheckBox)){
                    var flattenNestedObj = {},
                        child_obj = _.find(field.choices.choices, function(obj){ return obj.name == row_parent_value; });
					var relative_value = '';
					if (field.type === 'DATE' || field.type === 'DATE_TIME') {
						child_obj = _.find(options.date_placeholders, function(obj) {return obj.name == row_parent_value; })
					}
                    if (child_obj && child_obj.choices[val] === undefined || (options.searchable_fields.indexOf(field.name) !== -1 && options.meta_data[field.name] === undefined && !(_.include(options.lookup_fields, field.field_type)))){
                         if(!row_parent_value) {
                             showFilterError(filter, 'invalid_filter');
                             return;
                         }
                    }
                    function getFlattenNestedObj(field_obj) {
                        $.each(field_obj, function (k, currentLevel) {
                            flattenNestedObj[currentLevel.metadata.id] = currentLevel.metadata.name;
                            if (typeof (currentLevel.children) !== 'undefined') {
                                getFlattenNestedObj(currentLevel.children);
                            }
                        })
                    }
                    if(options.nestedLocations.indexOf(field.name) != -1){
                        getFlattenNestedObj(field.location_choices || field.choices);
                    }
                    var name = (row_data.agent_name || row_data.department_name || row_data.asset_name || flattenNestedObj[val]),
                        dom_type_list = ['text', 'paragraph', 'numeric', 'multi_tags'];

                    if(row_parent_name && !row_parent_value && !isValArray){
                        name = field_data.choices[val];
                    }
                    else if(row_parent_value && !(field.type === 'DATE' || field.type === 'DATE_TIME')){
                        var child_obj = _.find(field.choices.choices, function(obj){ return obj.name == row_parent_value; });
                        if (!child_obj) return;
                        var row_choice = child_obj.type === 'parser' ? child_obj.choices[val].name : child_obj.choices[val];
                        name = (child_obj.label + "." + row_choice);
                        // if field_id and item_id are present, then the value is referring to service items - therefore we look for the value in sr_meta_data
                        if (row_data.field_id !== undefined && row_data.item_id !== undefined){
                            name = (child_obj.label + "." + options.sr_meta_data[val]);
                        }
                    } else if(field && _.include(options.lookup_fields, field.field_type) && (options.meta_data[field.name] || (options.meta_data.lookupFields && options.meta_data.lookupFields[field.name]))){
                        //populating single lookup
                        name =  getLookupField(options, field, val);
                    } else if(['virtualsubtype_id', 'type_id'].includes(field.name)) {
						let selectedOption = Array.isArray(field.choices) && field.choices.find(choice => Number(choice.metadata.id) === Number(val));
						name = (selectedOption && selectedOption.data) || name || field.choices[val];
					} else {
                        name = name || field.choices[val];
					}

                    var field_dom_type;
                    if(field.dom_type == 'no_operator' && field.field_dom_type == 'text' && field.choices.length == 0) {
                        field_dom_type = field.field_dom_type; // set dom_type if field dom_type is no_operator for normal text field
                        row_data['field_class'] = field.field_class;
                    } else {
                        field_dom_type = (field_data && field_data.dom_type) || ((field.type === 'DATE' || field.type === 'DATE_TIME') ? 'date' : field.dom_type);
                    }

                    if(dom_type_list.indexOf(field_dom_type) != -1 && name == undefined){
                        name = val;
                    }
                    if(field_dom_type == 'date'){
						if(options.ops_list["date"] && options.ops_list["date"][0] && _.include(options.ops_list["date"][0]["options"],row_data.operator)){
							field_dom_type = "numeric";
							relative_value = options.ops_text[row_data.operator].split("'x'")[1];
						}else if((field.type === 'DATE' || field.type === 'DATE_TIME') && row_data.parent_value) {
							if (row_data.parent_value === 'system') {
								parent = I18n.t('js_translations.business_rules.filter_component.' + row_data.parent_value);
								child = I18n.t('js_translations.business_rules.filter_component.' + row_data.value);
								name = parent + '.' + child;
							}else if(row_data.parent_value === 'service_request_fields') {
								parent_val = _.find(options.date_placeholders, function(obj) { return obj.name == row_data.parent_value; });
								name = parent_val.label + '.' + options.sr_meta_data[row_data.value];
							} else {
								parent_val = _.find(options.date_placeholders, function(obj) { return obj.name == row_data.parent_value; });
								child_val =  _.find(parent_val.choices, function(obj) { return obj.name == row_data.value; });
								name = parent_val.label + '.' + child_val.label;
							}
						}else if(options.ops_list["date"] && options.ops_list["date"][1] && _.include(options.ops_list["date"][1]["options"],row_data.operator) && row_data.operator !== "is_in_the_range"){
							var parent_key = val.split('.')
							if(parent_key[0] && parent_key[1]){
								parent_placeholder = _.find(options.date_placeholders, function(obj) { return obj.name == parent_key[0]});
								child_placeholder = _.find(parent_placeholder.choices, function(obj) { return obj.name == parent_key[1]});
								name = parent_placeholder.label+'.'+child_placeholder.label;
								val = child_placeholder.name;
								row_parent_value = parent_placeholder.name;
							}
						}else{
							// handling is_in_the_range operator, convert array of value into string.
							if(val instanceof Array){
								val = val.join(" - ");
								isValArray = false;
							}
							if (val.indexOf(' - ') != -1){
								name = val;
							}
						}
                    }

                    var isMultiLevelSearchableField = field.multilevel && row_data.name && (options.searchable_fields.indexOf(row_data.name) != -1);
                    // Get searchable field text from meta data
					var clientState;
                    if(options.searchable_fields.indexOf(field.name) != -1 || field.name == 'group_id' || isMultiLevelSearchableField || field.lookup_type === 'locations'){
                        if (options.validateDeletedFields.indexOf(field.name) !== -1) {
                            name = options.meta_data[field.name][val];
                        }
                        else if (row_parent_value){
                            // options.searchable_fields - includes asset, agent, requesters, etc.. Check if sr_meta_dat holds key else search in choices
                            var childLabel = (options.sr_meta_data && options.sr_meta_data[val]) || child_obj.choices[val];
                            name = (child_obj.label + "." + childLabel);
                        } else if(field && _.include(options.lookup_fields, field.field_type) && (options.meta_data[field.name] || (options.meta_data.lookupFields && options.meta_data.lookupFields[field.name]))){
                           //populating location lookup
                           name = getLookupField(options, field, val)
                        }
                        else{
                            // multi level changes for populating meta-data
                            if(field.multilevel){
 								var isCustomLookup = field_data.data_source;
 								if( !(isValArray || isCustomLookup) ) {
									if(options.getModuleStatusAndName) {
										var moduleDetails = options.getModuleStatusAndName(options, row_data, val);
										clientState = moduleDetails.clientState;
										name = moduleDetails.name;
									} else {
										name = options.meta_data[row_data.name][val] || val;
									}
 								}
                             } else {
 								name = options.meta_data[field.name][val] || val;
                             }
                        }
                    }
                    if(field_data && _.include(options.lookup_fields, field_data.field_type) && (options.meta_data[field_data.name] || (options.meta_data.lookupFields && options.meta_data.lookupFields[field_data.name]))){
                        if(options.meta_data[field_data.name]){
                            name = options.meta_data[field_data.name][val];
                        } else if (options.meta_data.lookupFields[field_data.name]) {
							var data_source = options.meta_data.lookupFields[field_data.name];
							if(options.getModuleStatusAndName) {
								var moduleDetails = options.getModuleStatusAndName(options, row_data, val);
								clientState = moduleDetails.clientState;
								name = moduleDetails.name;
							} else if (data_source) {
                                name = options.meta_data[data_source][val];
                            }
                        }
                    }
					var isNoOperatorMultiselectNestedLocation = field.field_type == "no_operator_multiselect" && options.nestedLocations.indexOf(field.name) != -1;
					if (isValArray && field.field_type === 'text_with_list' && _.include(options.tags_operators, row_data.operator)) { // to handle tag operators value polpulating in condition
							create_obj = { "label": '', "name": '', "type": 'value', "dom_type": 'text_with_list', "multilevel_key": false, "isMultiselectValue": false, rowData: row_data, is_tag: true, tag_values: row_data.value.join(',') }
							filter_input.before(createItem(create_obj));
							filter.find('.has-word').select2({tags: [], selectOnBlur: true, tokenSeparators: [","], dropdownCssClass: "s2-empty"});
					} else if(options.hasMultiLevelValArray && isValArray && row_parent_value && !row_parent_name) {
                      renderMultipleMultiLevelFieldPill(field, row_parent_value, val, field_dom_type, filter_input, createItem)
					}
					else if(isValArray && (isNoOperatorMultiselectNestedLocation || options.nestedLocations.indexOf(field.name) == -1)){
						$.each(val, function () {
							if(isMultiLevelSearchableField && options.getModuleStatusAndName) {
								var moduleDetails = options.getModuleStatusAndName(options, row_data, this);
								clientState = moduleDetails.clientState;
								name = moduleDetails.name;
							}
							else if (isMultiLevelSearchableField && options.meta_data[row_data.name]) // multi level changes meta-data, array RHS value
							{
								name = options.meta_data[row_data.name][this] || this; 
							}
							else if (row_parent_name) { // multilevel name
								if (_.include(options.lookup_fields, field_data.field_type) && (options.meta_data[field_data.name] || (options.meta_data.lookupFields && options.meta_data.lookupFields[field_data.name]))) {
									if(options.meta_data[field_data.name]){
										name = options.meta_data[field_data.name][this];
									}else if(options.meta_data.lookupFields && options.meta_data.lookupFields[field_data.name]){
										var data_source = options.meta_data.lookupFields[field_data.name];
										if (data_source) {
											name = options.meta_data[data_source][this];
										}
									}
								}else{
									name = field_data.choices[this]
									labelNormalization(name)
								}
							} else if(isNoOperatorMultiselectNestedLocation) {
								name = flattenNestedObj[this];
							}
							else { name = field.choices[this]; }
							if (name != undefined) {
								var create_item_obj = { "label": name, "name": this, "type": 'value', "dom_type": field_dom_type, "multilevel_key": false, "isMultiselectValue": hasMultiselectSupport };
								if(options.getModuleStatusAndName) {
									create_item_obj.clientState = clientState;
								}
								filter_input.before(createItem(create_item_obj)); // ('Low', '3', 'value', 'choicelist')
							}
							else {
								if (!filter.hasClass("error")) {
									showFilterError(filter, 'invalid_filter');
								}
							}
						});
                    }
                    else if(name != undefined){
                        var isCheckBox = (field.field_type == 'custom_checkbox') || isMultiLevelCheckBox;
                        var create_obj = { "label": name, "name": val, "type": (isCheckBox ? 'value' : key), "dom_type": field_dom_type, "multilevel_key": row_parent_value, "isMultiselectValue": hasMultiselectSupport, "rowData": row_data };
						if(options.getModuleStatusAndName) {
							create_obj.clientState = clientState;
						}
                        filter_input.before(createItem(create_obj)); // ('Low', '3', 'value', 'choicelist')
                    }
                    else if(row_data.name == 'job_title' && field_dom_type == 'text_with_list'){ // to handle rq group edit of job_title condition
                    	var create_obj = { "label": name, "name": val, "type": 'value', "dom_type": field_dom_type, "multilevel_key": false, "isMultiselectValue": false, "rowData": row_data };
                        filter_input.before(createItem(create_obj));
                    }
                    else{
						// For dropdown with no_operator as dom_type, get saved value from choices and throw error if value does not exist.
						if(field.dom_type == 'no_operator' && field.field_dom_type == 'custom_dropdown') {
							val = field.choices[val];
						}
                        // Additional check to handle text and numeric cases(inside Reader Node in Workflow)
                        if(!val) {
                            showFilterError(filter, 'invalid_filter');
                        } else if(!options.allowEmptyRhs) {
							var create_obj = { "label": DOMPurify.sanitize(this), "name": DOMPurify.sanitize(this), "type": 'value', "dom_type": field_dom_type, "multilevel_key": false, "isMultiselectValue": false, "rowData": null, "relative_value": relative_value };
                            filter_input.before(createItem(create_obj));
                        }
                    }
                }
            });
        }

		function setSavedData(filter_data){
			init();
			
			var filter_list = container.find('.filter-list');
			var hasChoice;
			
			$.each(filter_data, function(index){
				filter_list.append(createRow());
				hasChoice = false;

                if (options._fieldsJSON) {
                    options.fieldsJSON = options._fieldsJSON;
                    delete options._fieldsJSON;
                }

                var filter = filter_list.find('> .filter-row').eq(index).find('.filter:first'),
					filter_input = filter.find('.filter-input').addClass('prevent'),
					row_data = this,
					row_parent_name = (row_data.parent_name != undefined) ? row_data.parent_name : false,
					row_name = row_parent_name || row_data.name,
					row_parent_value = (row_data.parent_value != undefined) ? row_data.parent_value : false,
					field = _.find(options.fieldsJSON, function(obj) { return obj.column_name == row_name || obj.name == row_name});
				var hasMultiselectSupport = (field && field.dom_type == "no_operator_multiselect") 
										|| (options.multiSelectOps_list.indexOf(row_data.operator) !== -1);
				var item_id = row_data.item_id || '',
					field_id = row_data.field_id || '' ;

				if(!field){
					showFilterError(filter, 'invalid_filter');
				}else if (options.multilevel_nested_field && row_data.nested_rules){
					setMultilevelNestedFieldsData(filter_list, filter_input, field, row_data, index);
				}else if(row_data.nested_rules){
					setNestedFieldsData(filter_list, filter_input, field, row_data, index);
				}else if(row_data.name === 'populate' || row_data.name === 'remove'){
					setDropdownchoices(options, filter_list, filter_input, field, row_data, index);
				}else{
                    fillConditionData({
                        condition: row_data,
                        filter: filter,
                        input: filter_input,
                        field: field,
                        parent: {name: row_parent_name, value: row_parent_value},
                        hasMultiselectSupport: hasMultiselectSupport
                    });

                    enableSubconditions(filter);
                    
                    // handle subconditions
                    if (row_data.subcondition_data) {
                        var subcondition = row_data.subcondition_data,
                            operator = Object.keys(subcondition || {})[0],
                            subconditions = subcondition[operator];

                        $.each(subconditions, function(index){
                            var parent_row = filter.closest('.filter-row'),
                                subcondition_container = parent_row.find('.subconditions');
                                subcondition_fieldsJSON = [];

                            subcondition_container
                                .append(createRow('subcondition', subcondition_container.is(':empty')));

                            if (operator === 'any') {
                                subcondition_container.find('.checkbox').prop("checked", true);
                            }

                            var subcondition_filter = subcondition_container.find('.filter').last();
                             
                            fillConditionData({
                                condition: this,
                                filter: subcondition_filter,
                                input: subcondition_filter.find('.filter-input'),
                                field: _.find(options.fieldsJSON, function(obj) {
                                            return obj.column_name == this.parent_name || obj.name == this.parent_name
                                        }),
                                parent: {name: this.parent_name, value: this.parent_value},
                                hasMultiselectSupport: hasMultiselectSupport
                            });
                        });

                    }
				}
			ItilUtil.handleEllipsis('#'+options.container.attr('id'));
			options.showFullTextForSelectedPill && showFullTextForValue();
			});
			if(options.handle_unique_selection_btn) {
				handleAddBtnForUniqueSelection();
			}
		}
		
		function showFilterError(filter, error_type){
			filter.addClass('error');
			filter.closest('.filter-row').append('<label class="filter-error">'+options.placeholders[error_type]+'</label>');
		}

        function getConditionsValues(filter, _parentInputs){
            var parentInputs = _parentInputs,
                parentValues = [];
            $.each(parentInputs, function(){
                parentValues.push(this.value)
            });
            return parentValues;
        }

        function enableSubconditions(filter){
            if (filter.closest('.subconditions').length) return;

            var filter_selected = filter.find('> .filter-selected'),
                selected_operator_val = filter_selected.eq(1).attr('value'),
                multilevel_data = getMultilevelData(filter_selected, filter),
                hasSubconditions = multilevel_data.field_obj.subconditions;

            if (hasSubconditions && filter_selected.last().attr('data-type') === 'value'
                && selected_operator_val === 'includes') {

                var filter_row = filter.closest('.filter-row'),
                    isValid = validateSubconditionData(filter, {
                                    multilevel_key: filter_selected.eq(0).attr('multilevel_key'),
                                    value: filter_selected.eq(0).attr('value')
                                });

                if (!filter_row.find('.subconditions').length && isValid) {
                    filter.addClass('has-subconditions');

                    var add_nested_row_btn = '<div class="filter-list subconditions filter-component mb14"></div>'
                            +'<a href="javascript:void(0)" class="add-filter-row subcondition">'
                            +'<i class="rounded-add-icon mr10 disable-link"></i>'
                            +(options.add_new_sub_condition_label ? options.add_new_sub_condition_label : options.placeholders.add_new_sub_condition)
                            +'</a>';

                    filter_row.append(add_nested_row_btn);
                } else if(filter_row.find('.subconditions').length && !isValid) {
                    removeSubconditionBlock(filter);
                }
            }
        }

        function switchFieldsJSON(filter, parent){
            // if !parent && filter has subcondition attr then set parent
            if (!parent) {
                if (filter.attr('data-has-subcondition')) {
                    var parent_row = filter.closest('.subconditions').closest('.filter-row').find('.filter:first');
                    var filter_selected = parent_row.find('.filter-selected').eq(0);
                    parent = {
                        attr: {
                            multilevel_key: filter_selected.attr('multilevel_key'),
                            value: filter_selected.attr('value')
                        },
                        values: getConditionsValues('filter', parent_row.find('input[name="value"]'))
                    };
                }
            }

            if (parent) {
                if (options._fieldsJSON) options.fieldsJSON = options._fieldsJSON;
                var choices = (_.find(options.fieldsJSON, function(obj){ return obj.name == parent.attr.multilevel_key }).choices);
                var fieldsJSON = [];
                choices.forEach(function(choice){
                    if (choice.name === parent.attr.value) {
                        if ((choice.subconditions || []).length) {
                            fieldsJSON = $.grep(choice.subconditions, function(_condition) {
                                return parent.values.indexOf(_condition.label) !== -1
                            });
                        }
                    }
                });
                options._fieldsJSON = options.fieldsJSON;
                options.fieldsJSON = fieldsJSON;
            } else if (options._fieldsJSON) {
                options.fieldsJSON = options._fieldsJSON;
                delete options._fieldsJSON;
            }
        }

        function validateSubconditionData(filter, attr){
            switchFieldsJSON(filter, {
                attr: attr,
                values: getConditionsValues('filter', filter.find('input[name="value"]'))
            });
            return options.fieldsJSON.length;
        }

        function removeSubconditionBlock(filter){
            filter.removeClass('has-subconditions');
            filter.closest('.filter-row').find('.subconditions').remove();
            filter.closest('.filter-row').find('.add-filter-row.subcondition').remove();
        }

        function getLookupField(options, field, val){
            var name = '';
            if(options.meta_data[field.name]){
                name = options.meta_data[field.name][val];
            } else if (options.meta_data.lookupFields[field.name]) {
                var data_source = options.meta_data.lookupFields[field.name];
                if (data_source) {
                    name = options.meta_data[data_source][parseInt(val)];
                }
            }
            return name;
        }

        function handleSubconditionBlock(filter){
            if (filter.hasClass('has-subconditions')) {
                // if no parent value chosen then remove subcondition block
                if(filter.find('.filter-selected').length < 3) {
                    removeSubconditionBlock(filter);
                    return;
                }
                
                var subcondition_container = filter.closest('.filter-row').find('.subconditions');
                if (subcondition_container.length) {
                    var parentValues = getConditionsValues('filter', filter.find('input[name="value"]'));
                    
                    // remove invalid suncondition based on parent value chosen
                    $.each(subcondition_container.find('.filter-selected[data-type="name"]'), function(){
                        if (parentValues.indexOf($(this).attr('multilevel_key')) === -1) {
                            $(this).closest('.filter-row').remove();
                        }
                    })

                    // remove checkbox if its only present in subcondition block
                    removeSubconditionCheckBox(subcondition_container, 1);

                    var filter_selected = filter.find('> .filter-selected').eq(0),
                        isValid = validateSubconditionData(filter, {
                                        multilevel_key: filter_selected.attr('multilevel_key'),
                                        value: filter_selected.attr('value')
                                    });

                    // still invalid parent i.e., subcondition data not available the remove subcondition block
                    !isValid && removeSubconditionBlock(filter);
                }
            }
        }

        function removeSubconditionCheckBox(container, length){
            if (container.children().length === (length || 2)) {
                container.find('.toggle-button-labelled-container').remove();
            }
        }
    }

    /** Start of implementation for service request multi level field select */
    function renderMultiLevelFields(selected_choices, multilevel_key, key, value, webreq_class) {
      // Filter out fields already selected
      if (selected_choices.indexOf(key) === -1) {
        return '<li name="'+key+'" class="'+webreq_class+'" multilevel_key="'+multilevel_key+'">'+value+'</li>';
      }
      return ''
    }

    function renderMultiLevelFieldsCategories(value, selected_choices) {
      // filter out field categories if all fields in category are selected
      var isSelectedOptionFromChoices, unselectedOptionsPresent, li = '';
      $.each(value, function(key1, value1){
        isSelectedOptionFromChoices = selected_choices.length && value1.choices[selected_choices[0]];
        unselectedOptionsPresent = Object.keys(value1.choices || {}).length > selected_choices.length;
        if(!selected_choices.length || (isSelectedOptionFromChoices && unselectedOptionsPresent)) {
          li += '<li name="'+this.name+'" multilevel>'+this.label+'<i class="ficon-arrow-right ml8 pull-right"></i></li>';
        }
      });
      return li
    }

    function renderMultipleMultiLevelFieldPill (field, row_parent_value, val, field_dom_type, filter_input, createItem) {
      // Loop of over array of multilevel fields selection
      var child_obj = _.find(field.choices.choices, function(obj){ return obj.name == row_parent_value; });
      $.each(val, function (index, value) {
            var choice_label = child_obj.choices[value];
            var name = child_obj.label + "." + choice_label;
            filter_input.before(createItem({ "label": name, "name": this, "type": 'value', "dom_type": field_dom_type, "multilevel_key": row_parent_value, "isMultiselectValue": true }));
      })
    }

    function redisplayMultiLevelDropdownTrigger(filter) {
      // When all options in mutileveldropdown are clicked the trigger is hidden
      // When the options are removed the trigger must be shown again
      filter.find('.filter-autosuggest').parent().removeClass('prevent');
    }
    /** End of implementation for service request multi level field select */

}(jQuery));
