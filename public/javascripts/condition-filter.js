
/**
 * @author venom
 */

function postProcessCondition(filter, id, initFeed, options){
	var initFeed = initFeed || {};
	if(filter && filter.domtype === 'autocompelete'){
    var autoSuggestUrlBuilder = options.autoSuggestUrlBuilder;
    var urlScript = filter.data_url+"?";
    if (_.isFunction(autoSuggestUrlBuilder)) {
      urlScript = autoSuggestUrlBuilder(filter);
    }
		new bsn.AutoSuggest(id, {
			script: urlScript,
			varname: "q",
			json: true,
			maxresults: 10,
			timeout: 3600000, 
			minchars: 1,
			shownoresults: false,
			id_as_value: true,
			cache: false,
			delay:200,
			className: 'autosuggest conditional-filter-autosuggest',
			formatResult: options.postProcessFormatResult,
		});

		Form.Element.activate(id);
		jQuery("#"+id).trigger("blur");		
	}
	if(filter && filter.domtype === 'autocompelete_select'){
		var data = {};
		if (_.include(['custom_lookup','custom_multi_lookup'], filter.field_type)){
			data['module'] = filter.module_name;
			data['field_name'] = filter.field_name;
		}
		var multiple = filter.multiple || false;
		jQuery("#"+id).select2({
			placeholder: filter.place_holder,
            minimumInputLength: 2,
            multiple: multiple,
            allowClear: true,
            data: [],
            dropdownCssClass: options.dropdownCssClass,
            ajax: {
                url: filter.data_url,
                dataType: 'json',
                data: function (term) {
                  var autoCompleteQueryBuilder = options.autoCompleteQueryBuilder;
                  if (_.isFunction(autoCompleteQueryBuilder)) {
                    return autoCompleteQueryBuilder(filter, term);
                  }
                  data['q'] = term;
 				  // To prevent sending current workspace_id for Department field in Scenario Automation page within ESM mode.
           		  var isESMDeptField = (filter.name === 'department_id') && !options.isMspMode;
				  if (window.currentWorkspace.id && !isESMDeptField) {
					data['workspace_id'] = window.currentWorkspace.id;
				  }
                  return data;
                },
                results: function (data) {
                  var results = [];
									var resultKey = _.find(Object.keys(data), key => !['meta'].includes(key));
                  jQuery.each(data[resultKey], function(i, item){
                    results.push({
											id: item.id,
											name: item.name || item.value,
											text: item.value,
											email: item.email,
											phone: item.phone,
											belongs_to_workspaces: item.belongs_to_workspaces,
											workspaces: item.workspaces,
											workspace: item.workspace
										});
                  });
                  return {results: results}

                }
            },
            initSelection : function (element, callback) {
              //This method is to populate initially selected items
              var results = multiple ? [] : undefined;
              if (initFeed["value"] != undefined) {
                values = JSON.parse("[" + initFeed["value"] + "]");
                for(var i in filter.init_selection) {
                 obj = filter.init_selection[i];
                  if (values.indexOf(obj.id) > -1) {
                    if (options.isMspMode && filter.name === 'workspace_id' && !obj.workspace && obj.state) {
                      obj.workspace = {
                        state: obj.state
                      };
                    }
                    if(multiple == true){
                      results.push(obj);
                    }
                    else{
                      results = obj
                      break;
                    }
                  }
                }
              }
              callback(results);
            },
            specialFormatting: true,
            formatResult: function(result) {
              if (_.isFunction(options.autoCompleteSelectFormatResult)) {
								return options.autoCompleteSelectFormatResult(result)
							}
							var name = result.name;
              display_result = "<b>"+ name + "</b><br><span class='select2_list_detail'></span>";
              return display_result;
            },
            formatSelection: function(result) {
              if (_.isFunction(options.autoCompleteSelectFormatSelected)) {
                return options.autoCompleteSelectFormatSelected(result);
              }
              return result.name;
            },
            formatNoMatches: function () { return "No matching results found"; },
            formatInputTooShort: function (input, min) {
              return I18n.t("js_translations.enter_characters", {char_count: (min - input.length)}) },
            formatSelectionTooBig: function (limit) {
              return "You can only select " + limit + " item" + (limit == 1 ? "" : "s"); },
          });	
          Form.Element.activate(id);
		  jQuery("#"+id).trigger("blur");	
	}
};
 
var preProcessCondition = function(types, list){
	types = $H(types);
	types.each(function(item){
		var listDrop = $A();
		$A(item.value).each(function(pair){
			var value = { name : pair, value : list[pair] };
			listDrop.push(value);
		});
		types.set(item.key, listDrop);
	});
	return types;
};

function getFilterInOptgroupFormat(filter){
	var _filter_group = [], _filter_children = []
	jQuery.each(filter, function(i, item){
		if(i == 0){
			_filter_group.push([item.name, item.value])
			return
		}
		if(item.name == -1 || i == filter.length){
			_filter_group.push(["------------------", _filter_children])
			_filter_children = []
		}else{
			if (item.name === 'hours_since_custom_status'){
				_filter_children.push([item.name+'_'+item.status_id, escapeHtml(item.value), item['unique_action']]);
			} else{
				_filter_children.push([item.name, escapeHtml(item.value), item['unique_action']]);
			}
		} 
	});
	_filter_group.push(["------------------", _filter_children]);
	return _filter_group;
};

/**
 * Updates the tooltip for a multi-stage element based on its ID and value.
 * This function checks if the element's content overflows (indicating ellipsis)
 * and sets a tooltip with the provided value if necessary.
 *
 * @param {string} id - The ID of the element to update the tooltip for.
 * @param {string} val - The value to set as the tooltip content.
 */
function updateMultiStageTooltip(id, val){
  setTimeout(() => {
    var parentElemSelector = `#s2id_${id} .select2-chosen`;
    var elemSelector = `#s2id_${id} .selected-value-container`;
    var elem = jQuery(parentElemSelector)[0];
    if (!elem) return;
    var nameHasEllipsis = elem.offsetWidth < elem.scrollWidth;
    if (nameHasEllipsis) {
      var tooltipElem = jQuery(elemSelector);
      tooltipElem && tooltipElem.addClass('tooltip');
    }
  });
}

function disableOtherSelectValue(item, container){
	var $this = jQuery(item.element[0]).parent(),
			target_name = { from : 'to', to : 'from' }[$this.prop('name')],
			target = $this.siblings('select[name="'+target_name+'"]').find("option:selected")
			target_value = target.val(),
			target_text = target.text();
			
	if(target_text == item.text && target_value != '--') jQuery(container).hide()

	return escapeHtml(item.text)
};

var selectedOptionList = $H();

function disableSingleSelectOnly(item, container){
	if(selectedOptionList.get(item.id)){
		jQuery(container).hide()
	}
	return item.text
}

function removeIfConditionMatches(elementVal, checkValue, DOMToBeRemovedIfTrue, DOMToBeRemovedIfFalse){
	if(elementVal==checkValue){
		DOMToBeRemovedIfTrue.remove();
	}else{
		if(DOMToBeRemovedIfFalse)
			DOMToBeRemovedIfFalse.remove();
	}
};

function  multiStageSelectOption(state){
	if (state.parentID) {
		var value = escapeHtml(state.name);
		return `<span class="selected-value-container" title="${value}">${value}</span>`;
	}
  var value = escapeHtml(state.value || state.text);
	return `<span class="selected-value-container" title="${value}">${value}</span>`;
}

function multiStageSelectOptionList(state) {
	return escapeHtml(state.value);
}

function multiStageSelectResultCssClass (state) {
	switch (state.type) {
		case 'multilevel':  {
			return 'condition-multistage condition-multistage-option';
		}
		case 'serviceItemLookup':  {
			return 'serviceItemLookup condition-multistage-option'
		}
		default:  {
			if (state.id === -1 && state.value.includes('---')) {
				return 'multistage-unselectable-option';
			}
		}
	}
}


var ADDITIONAL_AUTOCOMPLETE_FIELD_WITH_MULTISELECT_IN_MSP = ["location", "workspace_id", "departments"];

// Base rule function for managing multiple rule based UI components
// used in Virtual Agents [filters and actions], Senario automation

window.cache_arr = $H();
rules_filter = function(_name, filter_data, parentDom, options){
	var setting = {
			init_feed	       : [],
			add_dom		       : ".addchoice",
			rule_dom	       : ".rule_list",
			rem_dom		       : ".delete",
			operators	       : false,
			delete_last        : false,
			selectListArr      : [],
			empty_dom 	 	   : ".empty_choice",
			criteria 		   : "ticket",
			is_requester	   : false,
			orig_filter_data   : filter_data,
			onRuleSelect       : function(){},
			change_filter_data : function(_filter_data){return _filter_data},
			selected_module    : false,
			refreshed_list     : false,
			module             : ""
		};
	if ( options ) jQuery.extend( setting, options );

	// Setting initial data elements	
	var hg_data			= $H(),
	    hg_target       = $H(),

		operator_types	= setting.operators,
		//quest_criteria_types = setting.quest_criteria_types;
		name			= _name || "default",
		hidden_			= null,
		// Setting initial dom elements
		RULE_DOM	   	= parentDom + " " + setting.rule_dom,
		ADD_DOM			= parentDom + " " + setting.add_dom;

	var itemManager = {
		itemNumber:0,
		get:function(){
			return ++itemManager.itemNumber;
		},
		set: function(num) {
			this.itemNumber = num;
		}
	};

	function getRuleKey(key, $filter_select_list, fallback) {
		let statusId;
		if (key === 'hours_since_custom_status') {
			if (window.er_supervisor_condition_bug_fix) {
				const selectedData = $filter_select_list.select2('data');
				const match = filter_data.find(e => e.name === 'hours_since_custom_status' && e.value === selectedData.value);
				statusId = match && match.status_id;
			} else {
				if (fallback) {
					return key;
				}
				const selectedData = $filter_select_list.select2('data');
				statusId = selectedData && selectedData.status_id;
			}
		}
		return statusId ? key + '_' + statusId : key;
	}
	
	// Private Methods
	var domUtil = {
		add_sub_condition: function(ele, ele_text, ele_id, sub_index, val, choices, feed_data){
			if(ele.find("#title").length == 0)
			 	ele.prepend(jQuery("<div>").text(ele_text).attr("id", "title"));
			if(!ele.prev().hasClass('pos-rel'))
				ele.append(jQuery("<i>").addClass('ficon-subarrow sub-arrow-pos'));
			sub_rule = new rules_filter("sub_condition_"+ sub_index + "_" + val, choices, "#"+ele_id, {"operators": op_hash, "init_feed": feed_data || [], "no_sorting": true });
			return sub_rule;
		},

		remove_sub_condition: function(item){
			jQuery(item).parent().siblings('.conditionset').remove();
			jQuery(item).parent().siblings('fieldset.addchoice').remove();
		},

		add_sub_dropdown: function(select_ele){
			var ul = jQuery("<ul>").addClass("dropdown-menu");
			jQuery(select_ele).find("option:selected").each(function(index, item){
				var item_text = jQuery(item).text();
				var item_val = jQuery(item).val();
				ul.append(jQuery("<li>").append(jQuery("<a>").text(item_text).attr({"data-value": item_val, "data-ellipsis": true})));
			});
			return ul;
		},

		update_sub_dropdown: function(select_ele){
			var ele = select_ele.next()
			var ul = domUtil.add_sub_dropdown(select_ele);
			var fieldset = jQuery(ele).parents('.controls').siblings('.addchoice');
			fieldset.find('ul').remove();
			fieldset.append(ul);
		},

		reorderIds : function(){
			jQuery("#RuleList > fieldset").each(function(index, item){ 
				if(jQuery(item).find(".conditionset").length != 0){
					jQuery(item).find(".conditionset").each(function(subindex, subitem){ 
						var id = jQuery(subitem).attr("id");
						var last_suffix = id.split('_')[3];
						var correct_id = "sub_condition_" + index + "_" + last_suffix;
						jQuery("[name ='" + id + "']").attr("name", correct_id);
						jQuery("[name ='" + id + "_data']").attr("name", correct_id + "_data");
						jQuery(subitem).attr("id", correct_id);
					});
				}
			});
		},

		add_to_hash:
			function(h_data){
				// Hash list for dropdown
				if(setting.delete_last){
					h_data = h_data[0]['ticket'].concat(h_data[0]['solution']);

				}
                 
                 selectedOptionList = $H();
				h_data.each(function(option){
					if (option.type === 'multilevel' && option.fields && option.fields.length > 0){
						option.fields.forEach(function(field) {
							var updatedField = Object.assign({} ,field, {
								parentName: option.name
							});
							hg_data.set(option.name + '--' + field.value, updatedField);
							hg_data.set(field.name, updatedField);
						});
						hg_data.set(option.name, option);
					} else if (option.name === 'hours_since_custom_status'){
						hg_data.set(option.name+'_'+option.status_id, option);
					} else {
						hg_data.set(option.name, option);
					}
				});
                    
			},
		getContainer:
			function(name){
				var inner = jQuery("<div class='controls' />");
				var iconsContainer = jQuery('<div class="iconsContainer" />')
								.append("<i class=\"rounded-minus-icon delete\"></i>")
								.append("<span class='sort_handle'></span>")
				var outer = jQuery("<fieldset />")
								.append("<input type=\"hidden\" name=\""+name+"\" value=\"start\" />")
								.append(iconsContainer)
								.append(inner)
								.append("<input type=\"hidden\" name=\""+name+"\" value=\"end\" />");
				if(setting.no_sorting){
					 outer = jQuery("<fieldset />")
								.append("<input type=\"hidden\" name=\""+name+"\" value=\"start\" />")
								.append("<i class=\"rounded-minus-icon delete\"></i>")
								.append(inner)
								.append("<input type=\"hidden\" name=\""+name+"\" value=\"end\" />");
				}
				jQuery.data(outer, "inner", inner);
				return outer;
			},
		dom_size: 0,
		filter_size: 0,
		create_dom_dropdown: function({rule_name, filterList}){
			var elem;
			if (options.useMultistageDropdown) {
				elem = jQuery("<div />")
					.addClass("ruCls_"+name+' select2')
					.data('dropdownCssClass', "align_options " + options.dropdownCssClass);
			} else {
				elem = FactoryUI.optgroup(getFilterInOptgroupFormat(filterList), "name", "ruCls_"+name+' select2',
					{'minimumResultsForSearch':'10', 'specialFormatting': true}
				).data('dropdownCssClass', "align_options " + options.dropdownCssClass);
			}
			if (rule_name) {
				elem.val(rule_name);
			}
			return elem;
		},

    /**
		 * Adds a dropdown element to the DOM for filtering conditions.
		 * 
		 * @param {HTMLElement} r_dom - The root DOM element where the dropdown will be added.
		 * @param {jQuery} $filter_select_list - The jQuery object representing the dropdown element.
		 * @param {Array} filterList - The list of filter options to populate the dropdown.
		 * @param {string|null} rule_name - The name of the rule to pre-select in the dropdown (if any).
		 * @param {HTMLElement|string} innerElem - The inner element to append after the dropdown.
		 * 
		 * @description
		 * - If `useMultistageDropdown` is enabled in options, initializes a multi-stage dropdown using `multistageSelect2`.
		 * - Adds hidden input fields (`filter-name` and `filter-evaluateon`) to store additional metadata.
		 * - Handles dropdown initialization, selection changes, and tooltip updates for multi-stage dropdowns.
		 * - Appends the dropdown and other elements to the specified root DOM element.
		 * 
		 * @example
		 * var r_dom = document.createElement('div');
		 * var $filter_select_list = $('<select></select>');
		 * var filterList = [{ id: 'status', text: 'Status' }, { id: 'priority', text: 'Priority' }];
		 * add_dom_dropdown(r_dom, $filter_select_list, filterList, null, '<div class="dependent"></div>');
		 */
		add_dom_dropdown: function(r_dom, $filter_select_list, filterList, rule_name, innerElem) {
			if (options.useMultistageDropdown) {
				var hiddenNameEl = jQuery('<input type="hidden" data-id="filter-name" name="name" />');
				var hiddenEvaluateonEl = jQuery('<input type="hidden" data-id="filter-evaluateon" name="evaluate_on" />');
				jQuery.data(r_dom, "inner")
					.append($filter_select_list)
					.append(innerElem);
        var elementId = "ruCls_" + name + (this.filter_size + 1);
				$filter_select_list
					.multistageSelect2({
						placeholder: I18n.t("js_translations.multistage_select.placeholder_select_condition"),
						data: filterList,
						elementId: elementId,
						width: '180px',
						allowRemovePillListCass: true,
						dropdownCssClass: options.dropdownCssClass,
						initSelection: function(elem, callback) {
              var ruleName = elem.val() || rule_name; // elem.val() is required to get the current value, in some cases init selection gets triggered even thought it already got initialised
							if (!ruleName) return;
							ruleName = getRuleKey(ruleName, $filter_select_list, true);
							var data = hg_data.get(ruleName);
							callback({
								id: data.name || data.id,
								text: data.value,
								value: data.parentName ? `${data.parentName}.${data.value}`: data.value,
								evaluate_on: data.evaluate_on,
							});
							if (data.name) {
                hiddenNameEl.val(data.name);
                hiddenEvaluateonEl.val(data.evaluate_on || '');  
                jQuery.data(r_dom, "inner")
                  .prepend(hiddenNameEl)
                  .prepend(hiddenEvaluateonEl);
							}
              updateMultiStageTooltip(elementId, data.parentName ? `${data.parentName}.${data.value}`: data.value)
						},
						id: function (e) {
							if (e == undefined || e.name === - 1) return undefined;
							return e.name;
						},
						multiple: options.isMultiSelectAttribute || false,
						allowClear: false,
						formatResult: multiStageSelectOptionList,
						formatSelection: multiStageSelectOption,
						'minimumResultsForSearch': -1, 
						'specialFormatting': true,
						formatResultCssClass: multiStageSelectResultCssClass
					})
					.on('change', function() {
						var selectedValue = $filter_select_list.select2('val');
						var key = selectedValue.replace('.', '--');
						key = getRuleKey(key, $filter_select_list);
            var hg_item = hg_data.get(key);
						var val = hg_item.name;
						var evaluate_on = hg_item.evaluate_on;

						if (val) {
              hiddenNameEl.val(val);
							hiddenEvaluateonEl.val(evaluate_on);
							jQuery.data(r_dom, "inner")
                .prepend(hiddenNameEl)
                .prepend(hiddenEvaluateonEl);
            }
            updateMultiStageTooltip(elementId, hg_item.parentName ? `${hg_item.parentName}.${hg_item.value}`: hg_item.value)
				});
				this.filter_size += 1;
			} else {
			  jQuery.data(r_dom, "inner")
				  .append($filter_select_list)
				  .append(innerElem);
			}
		},
		add_dom: 
			function(){
				if(setting.is_requester) {
					setting.criteria = 'ticket';
					filter_data = $A(setting.orig_filter_data[setting.criteria]);
				}
				// Adding a new Filter DOM element to the Filter Container
				var r_dom = domUtil.getContainer(name);
				var filterList = [];
				if(setting.delete_last){
					var selected_quest = jQuery("input.quest_types[name='quest[category]']:checked").val();
					//var criteria_list = quest_criteria_types[selected_quest];
					filterList = setting.change_filter_data(filter_data[0][setting.selectListArr[selected_quest]]) || [];
				}
				else if(setting.refreshed_list)
				{  
                filterList = setting.change_filter_data(filter_data);
                }								 
				else 
				{
					filterList = filter_data;
				}
				
				$filter_select_list = domUtil.create_dom_dropdown({ filterList });
				if(parentDom=='#actionDOM')
					jQuery($filter_select_list).data('formatResult', disableSingleSelectOnly);

				if(setting.is_requester && parentDom=='#filterDOM'){
					jQuery.data(r_dom, "inner").append('<div class="btn-group condn-group-selection">'
															+ '<a href="#" class="ficon-ticket btn active tooltip" data-criteria="ticket" title="Ticket Fields"></a>'
															+ '<a href="#" class="ficon-user btn tooltip" data-criteria="requester" title="Requester Fields"></a>'
														+ '</div>'
														+ '<input type="hidden" name="evaluate_on" value="ticket" />');
				}

				domUtil.add_dom_dropdown(r_dom, $filter_select_list, filterList, null, "<div class='dependent' />");

				list_C = jQuery(parentDom).find(setting.rule_dom);
				r_dom.appendTo(list_C[0]);

				this.dom_size++;
				this.populateEmpty();
			},
		// To manage unmigrated data
		format_old_data:
			function(rule) {
				if(rule['name'] == 'contact_name') {
      				rule['name'] = 'name';
      				rule['evaluate_on'] = 'requester';
      			}
      			else if(rule['name'] == 'company_name') {
      				rule['name'] = 'name';
      				rule['evaluate_on'] = 'company';
      			}
      			else if(rule['name'] == 'location'){
      				rule['name'] = 'location';
      				rule['evaluate_on'] = 'requester'
      			}
      			else{
      				rule['evaluate_on'] = rule['evaluate_on'] || 'ticket';                  				
      			}
			},
		// Used to Edit pre-population
		feed_data:

         function(dataFeed){	
            dataFeed.each(function(rule){      
             try{
                  var r_dom	= domUtil.getContainer(name);
                  var inner	= jQuery("<div class = 'dependent' />");
                  var data_id = rule.name + itemManager.get();
                  var rule_name = rule.name === 'hours_since_custom_status' ? rule.name+'_'+rule.status_id : rule.name;
                  var hg_item = hg_data.get(rule_name);
                  var subconditions = rule.subconditions;
                  //hack to support autocomplete_select in both filters and actions
                  if(hg_item && hg_item.domtype == "autocompelete_select" && hg_item.unique_action == true){
                  	data_id = data_id + "action";
                  }
                  if(hg_item && hg_item.field_type)
                  	inner.append(FactoryUI.hidden("field_type", rule.field_type));
                  if (hg_item && hg_item.status_id){
                  	inner.append(FactoryUI.hidden("status_id", rule.status_id));
                  }
                  if(rule.operator){
                  	try{
                  		if(setting.is_requester) {
                  			// To manage unmigrated data
                  			domUtil.format_old_data(rule);

                  			filter_data = $A(setting.orig_filter_data[rule.evaluate_on]);
                  			domUtil.add_to_hash(filter_data);
                  		}
                     	opType = hg_data.get(rule_name).operatortype;
                     	if (opType === 'hours'  && ['inbound_count', 'outbound_count'].indexOf(rule_name) === -1 && jQuery('.rule_drop option:selected').val() == '2'){
							// hide is operator in the select2 if based on is business hours
							var operatorsValues = operator_types.get(opType).filter(function (el) { return el.name != 'is' });
						}
						else{
							var operatorsValues = operator_types.get(opType);
						}
                     	inner.append(FactoryUI.dropdown(operatorsValues, "operator", 'operator select2', {'minimumResultsForSearch':'10'}).val(rule.operator));
                    }catch(e){}
                  }	
                  if(rule.name == "set_nested_fields"){
                  	rule.name = rule.category_name;
                  	rule_name = rule.category_name;
                  }

              		if (rule.name == "approval_type") {
            			jQuery("#approval_choice_select").val(rule.value);
            			}

                  if(name == "event"){
	                  switch (hg_data.get(rule.name).type)
	                  {
	                 	case 1:
	                  	if(hg_data.get(rule.name).valuelabel)
                  			inner.append(FactoryUI.label(hg_data.get(rule.name).valuelabel, 'fromto_text'));	

	                  	inner.append(conditional_dom(hg_data.get(rule.name), data_id, name, rule, "value", 'select2 test_value_field ', {'minimumResultsForSearch':'10'}));
	                  	break;
	                  case 2:
	                  	from_select = conditional_dom(hg_data.get(rule.name), data_id, name, rule, "from", 'select2 test_from_field', {'minimumResultsForSearch':'10', 'formatResult':disableOtherSelectValue});
	                  	to_select = conditional_dom(hg_data.get(rule.name), data_id, name, rule, "to", 'select2 test_to_field', {'minimumResultsForSearch':'10', 'formatResult':disableOtherSelectValue});
	                  	
	                  	inner.append(FactoryUI.label(event_lang['from'], 'fromto_text'))
	                  				.append(from_select)
                  					.append(FactoryUI.label(event_lang['to'], 'fromto_text'))
                  					.append(to_select);
		                  break;
	                 	}
                	}
                	else{
						if(rule["identity"] && (rule["identity"] !== data_id)) {
							var lastValue = rule["identity"].split('add_task')[1];
							itemManager.set(lastValue);
						}
                		dom = conditional_dom(hg_data.get(rule_name), data_id, name, rule, "value", 'select2', {'minimumResultsForSearch':'10'});
                		if (rule.name == "send_approval_mail" && module_type == "ticket") { 
                			inner = dom;
                		} else {
                			inner.append(dom); 
                		}
                		//invokeRedactor("paragraph-redactor","cnt-fwd","class");
                	}

					var filterList = [];
					if(setting.delete_last){
						var selected_quest = jQuery("input.quest_types[name='quest[category]']:checked").val()
						//var criteria_list = quest_criteria_types[selected_quest];
						filterList = setting.change_filter_data(filter_data[0][setting.selectListArr[selected_quest]]);
					}
					else if(setting.refreshed_list)
				     {
                         filterList = setting.change_filter_data(filter_data);                  
                           }
					else {
						filterList = filter_data;
					}

					$filter_list_select = domUtil.create_dom_dropdown({ rule_name, filterList });
									if(parentDom=='#actionDOM')
										jQuery($filter_list_select).data('formatResult', disableSingleSelectOnly);


									if($filter_list_select.find(":selected").data("unique_action") == true) {
											selectedOptionList.set(rule.name, true)
											$filter_list_select.data("prevValue", rule.name);
									}
									if ( parentDom=='#filterDOM'){
										var op_type = hg_data.get(rule_name);
										if(op_type.operatortype === 'hours' && ['inbound_count', 'outbound_count'].indexOf(rule.name) === -1){
											$filter_list_select.addClass('time-filter');
										}
									}
									if(setting.is_requester && parentDom=='#filterDOM'){
										jQuery.data(r_dom, "inner").append('<div class="btn-group condn-group-selection">' 
																				+ '<a href="#" class="ficon-ticket tooltip btn" data-criteria="ticket" title="Ticket Fields"></a>'
																				+ '<a href="#" class="ficon-user tooltip btn" data-criteria="requester" title="Requester Fields"></a>'
																			+'</div>')
																	.append('<input type="hidden" name="evaluate_on" value="' + rule.evaluate_on + '" />');
										jQuery(r_dom).find('.btn[data-criteria='+rule.evaluate_on+']').addClass('active');
									}
									domUtil.add_dom_dropdown(r_dom, $filter_list_select, filterList, rule_name, inner);

                  list_C = jQuery(parentDom).find(setting.rule_dom);
                  r_dom.appendTo(list_C[0]);
                  if(rule.operator && (rule.operator == 'is_empty' || rule.operator == 'is_not_empty')){
                  	r_dom.find(".dependent.multiple_select").children().hide().attr('disabled',true).removeClass('required');
                  	r_dom.find(".autocompelete_select").hide().attr('disabled', true).removeClass('required');
                  }
                  if(hg_item.name == "send_approval_mail"){
                  	var icon_element = jQuery("<div id='app_reminder_helptext_div'><span><i id='app_reminder_helptext_icon' class= 'ficon-info_icon'></i></span><div class='hide' id='app_reminder_helptext'><span>You can easily setup automated reminders.<a href='https://support.freshservice.com/solution/articles/191018-service-request-approvals' target = '_blank'>Read more...</a></span></div></div>");
                  	r_dom.append(icon_element);
                  }
                  postProcessCondition(hg_data.get(rule_name), data_id, rule, {
                    isMspMode: options.isMspMode,
                    postProcessFormatResult: options.postProcessFormatResult,
                    autoCompleteSelectFormatResult: options.autoCompleteSelectFormatResult,
                    autoCompleteSelectFormatSelected: options.autoCompleteSelectFormatSelected,
                    autoSuggestUrlBuilder: options.autoSuggestUrlBuilder,
                    autoCompleteQueryBuilder: options.autoCompleteQueryBuilder,
                    dropdownCssClass: options.dropdownCssClass,
                  });
                  if(subconditions){
                  		var sub_index = r_dom.parent().find(">fieldset").index(r_dom);
                  		for(var i in subconditions)
                  		{
                  			var formObj;
                  			var ele_id = "sub_condition_" + sub_index + "_"+ i;
                  			var ele_text = r_dom.find('#sub_conditions_div select option[value ="'+ i +'"]').text();
                  			var ele = r_dom.find('#'+ele_id);
                  			window.cache_arr.set(i, subconditions[i]["choices"]);
							if(ele.length == 0){
								ele = jQuery("<div>").attr("id", ele_id).addClass('conditionset pos-rel');
								ele.append(jQuery("<div>").addClass("rule_list"));
								r_dom.append(ele);	
							}							
							var sub_rule = domUtil.add_sub_condition(ele, ele_text, ele_id, sub_index, i, subconditions[i]["choices"], subconditions[i]["edit_data"]);
							//To form json for subconditions during edit case
							formObj = jQuery('#'+ele_id).parents("form:first");
							sub_rule.get_filter_list('json', formObj);
                  		}
                  }

             }catch(e){}
            });
			this.dom_size = dataFeed.size()+1;
    },

    	refresh_item: 
    		function($element){
				filter_data = $A(setting.orig_filter_data[setting.criteria]);
				filterList = setting.change_filter_data(filter_data);

				var $controls = $element.parents('.controls'),
					$select = $controls.find('select');

				$select.select2('destroy').remove();
				$filter_list_select = FactoryUI.optgroup(getFilterInOptgroupFormat(filterList), "name", "ruCls_filter"+' select2', 
                     											{'minimumResultsForSearch':'10', 'specialFormatting': true})
																	.data('dropdownCssClass', "align_options " + options.dropdownCssClass);
				$controls.find('.dependent').empty();
				$controls.find('input[name=evaluate_on]').after($filter_list_select);
				domUtil.add_to_hash(filter_data);
    	},
        populateEmpty: 
        	function(){
				jQuery(parentDom).find(setting.empty_dom).toggle(this.dom_size < 1);
		},

		refresh_list:
			function(){
				jQuery(parentDom).find(setting.rule_dom).empty();
				hidden_.val("");
				this.dom_size = 1;
		},

		get_filter_list:
			function(_type, c_form){
				var serialArray	= jQuery(c_form).serializeArray(),
					serialHash		= $H(),
				 	setValue		= [],
				    tempConstruct	= $H(),
					type			   = _type || "object";
				  	flag			   = false;

				serialArray.each(function(item){
					if(item.name == name || flag){
						if(!serialHash.get(name)) 
							serialHash.set(name, $A());	
							
						if(item.value == 'start'){
							tempConstruct = $H();
							flag = true;
						}
						else if (item.value == 'end'){
						  if(tempConstruct.size() && !(tempConstruct.size() == 1 && (typeof tempConstruct.get('evaluate_on') != 'undefined')))
							  serialHash.get(name).push(tempConstruct.toObject());

							flag = false;
						}
						else if(item.value != -1){ 
							split_words = item.name.match(/(.*)\[(.*)\]/m)

							if(split_words!=null){
								hash_name = split_words[1]
								hash_key = split_words[2]
								currentHash = tempConstruct.get(hash_name) || {}
								currentHash[hash_key] = item.value
								tempConstruct.set(hash_name, currentHash)
							}else if(item.name!='name' //Hack for set_nested_fields
								&& tempConstruct.get(item.name)){
               	group_item = tempConstruct.get(item.name)
	              if(group_item instanceof Array)
	                group_item.push(item.value)
	              else
	                group_item = [group_item, item.value]
	              
	              tempConstruct.set(item.name, group_item);
         			}else{
                tempConstruct.set(item.name, item.value);
                		if(_.include(['custom_multi_select_dropdown', 'custom_multi_lookup'], item.value)){
                		  (name == 'filter' ? tempConstruct.set('getter', 'multi_select_fields') : tempConstruct.set('setter', 'update_to_ms'));
                		}else if (item.value == 'custom_lookup'){
                			(name == 'filter' ? tempConstruct.set('getter', 'lookup_fields') : tempConstruct.set('setter', 'update_to_lf'));
                		}
                		if (
                      options.isMspMode && _.include(ADDITIONAL_AUTOCOMPLETE_FIELD_WITH_MULTISELECT_IN_MSP, tempConstruct._object['name']) 
                      && tempConstruct._object['value']
                    ) {
                      tempConstruct._object['value'] = tempConstruct._object['value'].split(',');
                    }
                    if(
                      _.include(['custom_lookup', 'custom_multi_lookup'], tempConstruct._object['field_type']) && tempConstruct._object['value'] !== undefined && (name == 'filter' || tempConstruct._object['field_type'] == 'custom_multi_lookup')){
                			tempConstruct._object['value'] = tempConstruct._object['value'].split(',');
                		}
         			}
						}
					}
				});
				var current_filter = [],
				    save_data	    = [];
				
				current_filter = serialHash.get(name);

				jQuery(current_filter).each(function(index, item){
					if(item.name == "requested_catalog_items"){
						item.subconditions = {};
						var val  = [];
						if(typeof item.value == "string")
							val.push(item.value);
						else
							val = item.value;
						var obj = {};
						jQuery(val).each(function(subindex, subitem){
							var name = "sub_condition_"+ index + "_" + subitem + "_data";
							obj[subitem] = jQuery('[name ='+ name+' ]').val(); 
						});
						item.subconditions = obj;
					}
					if (item.name && item.name.indexOf('hours_since_custom_status') !== -1){
						item.name = 'hours_since_custom_status';
					}
				});

				if( current_filter && current_filter.length != 0 ){

					if(current_filter[0]['email_body'] != undefined)
					current_filter[0]['email_body'] = current_filter[0]['email_body'].replace(/(\r\n|\n|\r)/gm," ");

					save_data = (type != 'json') ? current_filter.toObject() : current_filter.fs_toJSON();
				}
				hidden_.val(save_data);

				this.populateEmpty && this.populateEmpty();
				return save_data;
			},
		init: 
			function(){
				filter_data = $A(setting.orig_filter_data);
				if(setting.is_requester) {
					filter_data = $A(setting.orig_filter_data[setting.criteria]);
				}

				filter_data.each(function(item){
					if(item.value != undefined){
						item.value = unescapeHtml(item.value)
					}
					else{
						jQuery.each(item, function(i, game_category){
							jQuery.each(game_category, function(j, game_option){
								game_option.value = unescapeHtml(game_option.value)
							})
						})
					}	
				})

				domUtil.add_to_hash(filter_data);
				

				if(setting.init_feed.size())
					domUtil.feed_data(setting.init_feed);
				else
					domUtil.add_dom();	
					
				this.populateEmpty();
			}
		};
	
	// Public Methods and Attributes
	var pub_Methods = {		
		add_filter:domUtil.add_new_filter,
		get_filter_list:domUtil.get_filter_list,
		get_size: (domUtil.dom_size - 1),
		refresh_list: domUtil.refresh_list
	};	 

	// Applying Events, filters and actions on Window ready initialization	
	// Init Constructor
	function init(){	
			hidden_ = jQuery('[name="'+ name + "_data" +'"]');
			if(hidden_.length == 0)				 
				hidden_ = jQuery('<input type="hidden" name="'+name+'_data' +'" value="" />')
							.prependTo(parentDom);	

			jQuery(parentDom)
				.find(setting.rule_dom)
				.sortable({ items: "> fieldset", containment: "parent", tolerance: "pointer", handle:"span.sort_handle",
					stop: function(event, ui){
						domUtil.reorderIds();
					}
				});

			jQuery(parentDom).parents('form:first').submit(function(e){
				if(parentDom=='#actionDOM'){
					removeIfConditionMatches(jQuery("input[name=need_authentication]:checked").val(), undefined, jQuery(".credentials"));
					removeIfConditionMatches(jQuery("input[name='content_layout']:checked").val(), 1, jQuery(".edit2"), jQuery(".edit1"));
					removeIfConditionMatches(jQuery("select[name=request_type]").val(), 1, jQuery('.request_content'));
					removeIfConditionMatches(jQuery("select[name=request_type]").val(), 5, jQuery('.request_content'));
					removeIfConditionMatches(jQuery(".api_webhook").attr("style"), "display: none;", jQuery('.api_webhook'), jQuery('.user_pass_webhook'));
				}
						
				jQuery.each(jQuery('.paragraph-redactor'), function(i, item) { 
					var $redactor = jQuery(item).data("redactor"); 
					if($redactor != "undefined") { 
						$redactor.deleteCursor(); 
						$redactor.changesInTextarea();
					} 
				});
				domUtil.get_filter_list('json', this);
				// return false;
			});

			jQuery(document).off('click', '.l_placeholder');
			jQuery(document).on("click", ".l_placeholder", function(ev){
				ev.preventDefault();
				// active_email_body = jQuery(this).prev();

				module_name = setting.module;
                if(!module_name.empty() && module_name != "ticket" )
                {
	                k = jQuery("#target_div").find('.select2').length == 2 ? jQuery("#target_div").find('.select2')[1] :jQuery("#target_div").find('.select2')[0];                
	                sel_target = k.options[k.selectedIndex].value;
	                if(module_name == sel_target)
			            jQuery('#place-dialog').slideDown();
			        else
			            jQuery('#place-dialog-support').slideDown();
			    }
		        else{
					jQuery('#place-dialog').slideDown('fast', function(){
						jQuery(this).groupPlaceholders({'truncateItems': false});
					});
		        }
			});

			// Binding Events to Containers
			// Filter on change action 
			jQuery(parentDom).off("change", ".ruCls_"+name);
			jQuery(parentDom).on("change", ".ruCls_"+name, 
						function(){ 
							if (!this.value) return;
							domUtil.remove_sub_condition(this);
							var rule_drop = jQuery(this).next().empty(),
									$this = jQuery(this);
							if(this.value !== -1){
								var hg_item;
								var keys = this.value.split('.');
								if (keys.length > 1) {
									hg_item = hg_data.get(keys[0])['fields'].find(function (el) { return el.value == keys.slice(1).join('.') });
								} else {
									var key = this.value;
									key = getRuleKey(key, jQuery(this));
									hg_item = hg_data.get(key);
								}
								var data_id = hg_item.name + itemManager.get();
								if (hg_item.operatortype === 'hours' && ['inbound_count', 'outbound_count'].indexOf(hg_item.name) === -1){
									$this.addClass('time-filter');
								}
								if(hg_item && hg_item.domtype == "autocompelete_select" && hg_item.unique_action == true){
			                  		data_id = data_id + "action";
			                  	}
								if(hg_item.field_type){
									rule_drop.append(FactoryUI.hidden("field_type", hg_item.field_type));
								}
								if (hg_item.status_id){
									rule_drop.append(FactoryUI.hidden("status_id", hg_item.status_id));
								}

								if(hg_item.operatortype){
									var op_types = '';
									if (hg_item.operatortype === 'hours'  && ['inbound_count', 'outbound_count'].indexOf(hg_item.name) === -1 && jQuery('.rule_drop option:selected').val() == '2'){
										// hide is operator in the select2 if based on is business hours
										op_types = operator_types.get(hg_item.operatortype).filter(function (el) { return el.name != 'is' });
									}
									else{
										op_types = operator_types.get(hg_item.operatortype);
									}
									rule_drop.append(FactoryUI.dropdown(op_types, "operator", 'operator select2', {'minimumResultsForSearch':'10'}));
								}

								if($this.find(":selected").data("unique_action") == true) selectedOptionList.set($this.val(), true)
								if($this.data("prevValue") != $this.val()) selectedOptionList.set($this.data("prevValue"), false)
								
								$this.data("prevValue", $this.val());
								if( name == "event"){
                  switch (hg_item.type)
                  {
                 	case 1:
                  	if(hg_item.valuelabel)
              				rule_drop.append(FactoryUI.label(hg_item.valuelabel, 'fromto_text'));

                  	rule_drop.append(conditional_dom(hg_item, data_id, name, {value:'--'}, "value", 'select2 test_value_field ', {'minimumResultsForSearch':'10'}));
                  	break;
                   case 2:
                  	from_select = conditional_dom(hg_item, data_id, name, {from:'--'}, "from", 'select2 test_from_field', {'minimumResultsForSearch':'10', 'formatResult':disableOtherSelectValue});
                  	to_select = conditional_dom(hg_item, data_id, name, {to:'--'}, "to", 'select2 test_to_field', {'minimumResultsForSearch':'10', 'formatResult':disableOtherSelectValue});

                  	rule_drop.append(FactoryUI.label(event_lang['from'], 'fromto_text'))
                							.append(from_select)
                  						.append(FactoryUI.label(event_lang['to'], 'fromto_text'))
                  						.append(to_select);
                  	break;
                 	}
                }else{
                	var default_value = (hg_item.domtype == "nested_field") ?  {value:'--'} : null
                	dom = conditional_dom(hg_item, data_id, name, default_value, "value", 'select2', {'minimumResultsForSearch':'10'} );
                  rule_drop.append(dom);
                  if(hg_item.name == "send_approval_mail"){
                  	var icon_element = jQuery("<div id='app_reminder_helptext_div'><span><i id='app_reminder_helptext_icon' class= 'ficon-info_icon'></i></span><div class='hide' id='app_reminder_helptext'><span>You can easily setup automated reminders.<a href='https://support.freshservice.com/solution/articles/191018-service-request-approvals' target = '_blank'>Read more...</a></span></div></div>");
                  	rule_drop.append(icon_element);
                  	if(!localStorage.getItem('approval-reminder')){
                  		localStorage.setItem('approval-reminder',true)
                  		jQuery("#app_reminder_helptext").show();
                  	}
				  }
				  if(hg_item.name == "add_task") {
					invokeRedactor("paragraph-redactor","task","class");
					jQuery('[name="'+data_id+'[group_belongs]"]').trigger('change');
					jQuery('[name="'+data_id+'[workspace_id]"]').trigger('change');
				  } else {
				  	//New Action			  		
					invokeRedactor("paragraph-redactor","cnt-fwd","class");
				  }
                }
								postProcessCondition(hg_item, data_id, null, {
                  isMspMode: options.isMspMode,
                  postProcessFormatResult: options.postProcessFormatResult,
                  autoCompleteSelectFormatResult: options.autoCompleteSelectFormatResult,
                  autoCompleteSelectFormatSelected: options.autoCompleteSelectFormatSelected,
                  autoSuggestUrlBuilder: options.autoSuggestUrlBuilder,
                  autoCompleteQueryBuilder: options.autoCompleteQueryBuilder,
                  dropdownCssClass: options.dropdownCssClass,
                });
							}
						});
		

			jQuery(parentDom).on("change", ".webhook select[name=request_type]", function(){
					var request_content = jQuery(this).parent().parent().find('.request_content');
					if(jQuery(this).val()==1 || jQuery(this).val()==5)
						request_content.slideUp('slow');
					else
						request_content.slideDown('slow');
				});

			jQuery(parentDom).on("change", ".webhook input[name=need_authentication]", function(){
				jQuery(this).parent().parent().parent().find('.credentials').slideToggle();
			});

			jQuery(parentDom).on("click", ".webhook .credentials_toggle", function(){
					current_credential = jQuery(this).parent();
					current_credential.hide();
					current_credential.siblings().show();
				});

			jQuery(parentDom).on("change", ".webhook input[name=content_layout]", function(){
					divs = jQuery(this).parent().parent().find('.edit1,.edit2')
					divs[1].toggle();
					divs[0].toggle();
				});

			jQuery(parentDom).on("change", ".webhook .params_div .checkbox", function() {
				if(this.checked) {
			  	jQuery(this).parent().addClass('highlighted');
				}else{
					jQuery(this).parent().removeClass('highlighted');
				}
			});

			jQuery(parentDom).on("change", ".webhook input[name=content_type]", function(){
				advanced_rb = jQuery(this).parent().parent().parent().find('input[name=content_layout][value=2]').first();
				if(jQuery(this).val()==3){
					advanced_rb.attr("disabled", true);
					jQuery('label[for='+advanced_rb.attr("id")+']').addClass('muted');
					jQuery(this).parent().parent().parent().find('input[name=content_layout][value=1]').click();
				}else{
					advanced_rb.enable();
					jQuery('label[for='+advanced_rb.attr("id")+']').removeClass('muted');
				}
			});

			jQuery(parentDom).on("click", ".webhook a[href='#change_password']", function(){
				jQuery(this).hide();
				jQuery(this).parent().find('.password').show();
			});
			
			jQuery(parentDom).on("change", "select, :text, textarea", function(){
					var formObj = jQuery(parentDom).parents('form:first');
					var current_val = jQuery(this).val();
					if(current_val == 'is_empty' || current_val == 'is_not_empty'){
						jQuery(this).closest('.dependent').find('.dependent.multiple_select').children().hide().attr('disabled',true).removeClass('required');
						jQuery(this).closest('.dependent').find('.autocompelete_select').hide().attr('disabled', true).removeClass('required');
					}else{
						jQuery(this).closest('.dependent').find('.dependent.multiple_select').children().show().attr('disabled',false).addClass('required');
						jQuery(this).closest('.dependent').find('.autocompelete_select').show().attr('disabled', false).addClass('required');
					}
					setting.onRuleSelect.apply(this,[this,domUtil.get_filter_list('json', formObj),formObj])
				});

			jQuery(ADD_DOM).off('click').on("click", function(){
				domUtil.add_dom();
			});

			// Delete button action
			jQuery(parentDom)
      .on("click", '.delete', function(){
							filter = jQuery(this).parents('fieldset');
							selectedOptionList.set(filter.find("select.ruCls_filter, input[data-id='filter-name'], select.ruCls_action, select.ruCls_event").val(), false)
							if(setting.delete_last || (filter.parent().children().size() != 1)){
								filter.remove();
								domUtil.dom_size--;
							}
							else if(setting.subcondition_remove){
								var sub_condition_select = jQuery(filter.parents("fieldset").find('#sub_conditions_div select'));
								if(sub_condition_select.length != 0){
									var existing_val_arr = sub_condition_select.val();
									if(existing_val_arr.length == 1){
										filter.parents("fieldset").find("fieldset.addchoice").hide();
									}
									filter.parents('.conditionset')[0].remove();
									domUtil.dom_size--;	
								}
							}

							var formObj = jQuery(parentDom).parents('form:first');
							setting.onRuleSelect.apply(this,[this,domUtil.get_filter_list('json', formObj),formObj]);
						});		

			//Sub conditions DOM
			jQuery(document).off("click", "#sub_conditions_trigger");
			jQuery(document).on("click", "#sub_conditions_trigger", function(){
				var select_ele = jQuery(this).prev();
				jQuery(this).addClass("disabled");
				if(jQuery(this).parents("fieldset").find("fieldset.addchoice").length == 0){
					var fieldset = jQuery("<fieldset>").addClass("addchoice").attr("data-toggle", "dropdown");
					var ul = domUtil.add_sub_dropdown(select_ele);
					fieldset.append(jQuery("<i>").addClass("rounded-add-icon add pull-left"))
					.append(jQuery("<p>").text("Add new sub condition"))
					.append(jQuery("<i>").attr("data-toggle", "dropdown").addClass("dropdown-toggle ficon-caret-down"))
					.append(ul);
					jQuery(this).parents("fieldset").append(fieldset);	
				}
				else{
					jQuery(this).parents("fieldset").find("fieldset.addchoice").show();	
				}
			});

			jQuery(document).off("click", "fieldset.addchoice ul.dropdown-menu li a");
			jQuery(document).on("click", "fieldset.addchoice ul.dropdown-menu li a", function(event){
				var fieldset = jQuery(this).parents("fieldset.open");
				var val = jQuery(this).data("value");
				var sub_index = fieldset.parent().find(">fieldset").index(fieldset);
				var ele_id = "sub_condition_" + sub_index + "_"+ val;
				var ele_text = jQuery(this).text();
				var ele = fieldset.find('#'+ele_id);
				var data = window.cache_arr.get(val);
				if(ele.length == 0){
					ele = jQuery("<div>").attr("id", ele_id).addClass('conditionset pos-rel');
					ele.append(jQuery("<div>").addClass("rule_list"));
					jQuery(this).parents("fieldset.addchoice").before(ele);	
				}
				if(data){
					domUtil.add_sub_condition(ele, ele_text, ele_id, sub_index, val, data);
				}
				else{
					ele.addClass("loading-box");
					jQuery.ajax({
					url: '/itil/ticket_va/fetch_mod_custom_fields',
					data: { mod: "catalog_item", mod_id: val },
					success: function(response){
						 window.cache_arr.set(val, response);
						 ele.removeClass("loading-box");
						 domUtil.add_sub_condition(ele, ele_text, ele_id, sub_index, val, response);
					}
					});	
				}
			});

			jQuery(document).off('change', '#sub_conditions_div select');
			jQuery(document).on('change', "#sub_conditions_div select", function(){
				var values = jQuery(this).val();
				if(!values){
					jQuery(this).parents(".controls").nextAll(".addchoice").hide();
					jQuery(this).siblings("#sub_conditions_trigger").addClass("disabled");
				}
				else if(values && values.length == 0)
					jQuery(this).siblings("#sub_conditions_trigger").addClass("disabled");
				else{
					if(jQuery(this).parents(".controls").nextAll(".addchoice").is(":visible"))
						jQuery(this).siblings("#sub_conditions_trigger").addClass("disabled");	
					else
						jQuery(this).siblings("#sub_conditions_trigger").removeClass("disabled");	
				}
				jQuery(this).parents('fieldset').find('.conditionset').each(function(index, item){ 
					var id = jQuery(item).attr('id').split("_")[3]; 
					if(jQuery.inArray(id, values) == -1){
						jQuery(item).remove();
					}
				});
				domUtil.update_sub_dropdown(this);
			});

      jQuery(document).off('click.reminder_icon', "#app_reminder_helptext_div i");
			jQuery(document).on('click.reminder_icon', "#app_reminder_helptext_div i", function(){
          		jQuery("#app_reminder_helptext").toggle();
          	});
          	jQuery("body").off('click.reminder_helptext');
          	jQuery("body").on('click.reminder_helptext',function(ev){
          		if(jQuery(ev.target).attr('id') != "app_reminder_helptext_icon" && !(jQuery(ev.target).parents("#app_reminder_helptext").length || jQuery(ev.target).attr('id') == "app_reminder_helptext")){
          			jQuery("#app_reminder_helptext").hide();
          		}
          	});

			jQuery(parentDom).on('click', ".condn-group-selection .btn", function(e) {
							e.preventDefault();
							var $this = jQuery(this);
							setting.criteria = $this.data('criteria');
							$this.parent().siblings('input[name=evaluate_on]').val(setting.criteria);
							$this.siblings().removeClass('active');
							$this.addClass('active');
							domUtil.refresh_item($this);
							$this.parents('.controls').nextAll().filter(":not('input')").remove();
						});
			jQuery(parentDom).on('click', ".condn-group-selection .btn", function(e) {
							e.preventDefault();
							var $this = jQuery(this);
							setting.criteria = $this.data('criteria');
							$this.parent().siblings('input[name=evaluate_on]').val(setting.criteria);
							$this.siblings().removeClass('active');
							$this.addClass('active');
							domUtil.refresh_item($this);
						});
			domUtil.init();
			invokeRedactor("paragraph-redactor:not('.add-task-scenario')","cnt-fwd","class");
			invokeRedactor("paragraph-redactor.add-task-scenario","task","class")
		}init();

		return pub_Methods;
	};
