/**
 * @author venom
 */

function postProcessCondition(filter, id){
	if(filter && filter.domtype === 'autocompelete'){
		new bsn.AutoSuggest(id, {
			script: filter['data_url']+"?",
			varname: "q",
			json: true,
			maxresults: 10,
			timeout: 3600000, 
			minchars: 1,
			shownoresults: false,
			id_as_value: true,
			cache: false,
			delay:200
		});
		Form.Element.activate(id);
		jQuery("#"+id).trigger("blur");		
	}
}
 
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
	var _filter_group = [], _filter_children = [];
	jQuery.each(filter, function(i, item){
		if(i === 0){
			_filter_group.push([item.name, item.value]);
			return
		}
		if(item.name === -1 || i === filter.length){
			_filter_group.push(["------------------", _filter_children]);
			_filter_children = []
		}else{
			_filter_children.push([item.name, escapeHtml(item.value), item['unique_action']])
		} 
	});
	_filter_group.push(["------------------", _filter_children]);
	return _filter_group;
}

function disableOtherSelectValue(item, container){
	var $this = jQuery(item.element[0]).parent();
	var target_name = { from : 'to', to : 'from' }[$this.prop('name')];
	var target = $this.siblings('select[name="'+target_name+'"]').find("option:selected");
	var target_value = target.val();
	var target_text = target.text();

	if(target_text === item.text && target_value !== '--') jQuery(container).hide();

	return escapeHtml(item.text)
}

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
}

// Base rule function for managing multiple rule based UI components
// used in Virtual Agents [filters and actions], Scenario automation

window.cache_arr = $H();

report_rules_filter = function(_name, filter_data, parentDom, options){

	var setting = {
		init_feed	       : [],
		add_dom		       : ".addchoice",
		rule_dom	       : ".rule_list",
		rem_dom		       : ".delete",
		operators	       : false,
		delete_last        : false,
		selectListArr      : [],
		empty_dom 	 	   : ".empty_choice",
		onRuleSelect       : function(){},
		change_filter_data : function(_filter_data){return _filter_data},
		selected_module    : false,
		refreshed_list     : false,
		module             : ""
	};
	options && jQuery.extend(setting, options);

	// Setting initial data elements	
	var hg_data			= $H(),
		operator_types	= setting.operators,
		//quest_criteria_types = setting.quest_criteria_types;
		name			= _name || "default",
		hidden_			= null,

		// Setting initial dom elements
		RULE_DOM	   	= parentDom + " " + setting.rule_dom,
		ADD_DOM			= parentDom + " " + setting.add_dom;

	var itemManager = {
		itemNumber:0,
		get:function(){ return ++itemManager.itemNumber; }
	};
	
	// Private Methods
	var domUtil = {

        dom_size: 0,

        // Adds a new sub-condition DOM for a nested multi select item [ OPERATORTYPE : multi_select, DOMTYPE: nested_multi_select ]
		add_nested_sub_condition: function(el, elId, val, choices, feedData, currentLevel) {

			el.find('i').length === 0 && el.append(jQuery("<i>").addClass('ficon-subarrow sub-arrow-pos'));
            
            var options = { 
            	"operators": op_hash, 
            	"init_feed": feedData || [], 
            	"no_sorting" : false, 
            	"subcondition_remove": true,
            	"currentLevel": currentLevel 
            };
            return new (Function.prototype.bind.call(report_rules_filter, this, ("sub_condition_" + val), choices, ("#" + elId), options));
        },

		add_sub_condition: function(ele, ele_text, ele_id, val, choices, feed_data) {
			if(ele.find("#title").length === 0){
			 	ele.prepend(jQuery("<div>").text(ele_text).attr("id", "title"));
			}

			if(ele.find('i').length === 0){
				ele.append(jQuery("<i>").addClass('ficon-subarrow sub-arrow-pos'));
			}
			
			var options = { 
				"operators": op_hash, 
				"init_feed": feed_data || [], 
				"no_sorting": false, 
				"subcondition_remove": true 
			};
			return new report_rules_filter('sub_condition_'+val, choices, '#'+ele_id, options);
		},

		remove_sub_condition: function(item){
			jQuery(item).parent().siblings('.conditionset').remove();
			jQuery(item).parent().siblings('fieldset.addchoice').remove();
		},

		add_sub_dropdown: function(select_ele){
			var ul = jQuery("<ul>").addClass("dropdown-menu reports-custom-dropdown");
			jQuery(select_ele).find("option:selected").each(function(index, item){
				var item_text = jQuery(item).text();
				var item_val = jQuery(item).val();
				ul.append(jQuery("<li>").append(jQuery("<a>").text(item_text).attr({"data-value": item_val, "data-ellipsis": true})));
			});
			return ul;
		},

		rerender_charts: function (){
			var filter_data_dom = jQuery('input[name="filter_data"]');
			var data, index, sub_condition_data;

			if(filter_data_dom.val() !== "" && arguments.length === 0){
				data = JSON.parse(filter_data_dom.val());
				data.each(function(e,i){
					if(e.fieldtype === "sr_service_item"){
						index = i;
						return;
					}
				});
				sub_condition_data = data[index];
			}

			// dummy filter data when service item or catalogue condition is deleted
			if(typeof arguments[0] === "object" && arguments[0].delete === true){
				sub_condition_data = { operator: "in", value: -1 };
			}

			jQuery.ajax({
				url:'/itil/custom_reports/ticket/fetch_service_item_report_properties',
				type: 'POST',
				dataType: 'script',
				data: sub_condition_data
			});
		},

		update_sub_dropdown: function(select_ele){
			var ele = select_ele.next();
			var ul = domUtil.add_sub_dropdown(select_ele);
			var fieldset = jQuery(ele).parents('.controls').siblings('.addchoice');
			fieldset.find('ul').remove();
			fieldset.append(ul);
		},

		add_to_hash: function(h_data){

			// Hash list for dropdown
			if(setting['delete_last']){
				h_data = h_data[0]['ticket'].concat(h_data[0]['forum'],h_data[0]['solution']);
			}

			selectedOptionList = $H();

			h_data.each(function(option){
				hg_data.set(option.name, option);
			});
		},

		getContainer: function(name){
			var inner = jQuery("<div class='controls' />");
			var outer = jQuery("<fieldset />")
							.append("<input type=\"hidden\" name=\""+name+"\" value=\"start\" />")
							.append("<i class=\"rounded-minus-icon delete\"></i>")
							.append(inner)
							.append("<input type=\"hidden\" name=\""+name+"\" value=\"end\" />");
			if(setting.no_sorting){
				 outer = jQuery("<fieldset />")
							.append("<input type=\"hidden\" name=\""+name+"\" value=\"start\" />")
							.append(inner)
							.append("<input type=\"hidden\" name=\""+name+"\" value=\"end\" />");
			}
			jQuery.data(outer, "inner", inner);
			return outer;
		},

		get_filter_data: function(filterList, current_val, subconditions){
			var date_dom_sel_val = jQuery('#dateDOM').find('select.ruCls_date').val();
			var date_dom_arr = [], existingList = [];
			date_dom_arr.push(date_dom_sel_val);

			jQuery('#filterDOM').find('select.ruCls_filter').each(function(index, obj){
				var val = jQuery(obj).val();
				if(val !== -2)
					existingList.push(val);
			});

			if(subconditions !== undefined){
				subconditions.each(function(index, obj){
					var val = jQuery(obj).val();
					if(val != -2)
						existingList.push(val);
				});
			}

			var merged_arr = existingList.length != 0? jQuery.merge(existingList, date_dom_arr) : date_dom_arr;	
			jQuery(merged_arr).each(function(index, ele){
				filterList = jQuery.grep(filterList, function(obj){
					if(obj.name == current_val){
						return true;
					}
					return obj.name != ele;
				});
			});
			return filterList;
		},

		/* 
		 *	DOMTYPE : Nested Multi Select
		 *
		 *  Ensures the add button remains disabled when the immediate child level is present and vice versa.
		 */ 
		validateNestedMultiSelectAddButtons: function() {
			var $fieldsets = jQuery('#filterDOM').find('#RuleList').find('>fieldset');

			// disable add button if no child / no dom / no operator
			var validate = function(fs) {
				var $fs = jQuery(fs);
				var currentLevelTrigger = $fs.find('> .controls > .dependent [class*="_trigger"]');
                var $nextLevel = $fs.find('>.conditionset.subconditions').length;
				($nextLevel > 0) ? currentLevelTrigger.addClass('disabled') : currentLevelTrigger.removeClass('disabled');
			};

			_.each($fieldsets, function(fs) {
				var $fieldset = jQuery(fs);
				var $innerFS = $fieldset.find('.rule_list').first().find('>fieldset');
				($innerFS.length > 0) ? _.each($innerFS, validate) : validate($fieldset);
			});
		},

		handle_and_operator : function(){
			var $filterFieldset = jQuery('#filter-fields').find('fieldset');
			var len = $filterFieldset.length;
            $filterFieldset.each(function(index, item){
            	var $dependent = jQuery(item).find(".dependent");
				if(jQuery(item).find("select:first").val() !== -2 && index < len-2 ){
					if(jQuery(item).find(".dependent + span").length === 0){
                        $dependent.after("<span class='op'>AND</span>");
					}
					if($dependent.find('#sub_conditions_trigger').length) {
                        jQuery(item).find(".dependent:first").next('span').hide();
                    }
                    domUtil.validateNestedMultiSelectAddButtons();
				} else {
					jQuery(item).find(".dependent").next().remove();
				}
			});
		},

		trigger_update_events: function(){
			jQuery('#dateDOM').find('.ruCls_date').trigger('updateEvent');

			var $filterDOM = jQuery('#filterDOM');
            $filterDOM.find('.ruCls_filter').trigger('updateEvent');
            $filterDOM.find('.ruCls_sub_filter').trigger('updateEvent');
		},

		get_filter_list_dom: function(filterList, name, selected_val){
			var $filter_select_list = FactoryUI.dropdownwithoptioncls(filterList,  "name", "ruCls_"+name+' select2', {'minimumResultsForSearch':'10'});

			if(selected_val){
				$filter_select_list.val(selected_val);
			}

			if(jQuery($filter_select_list).is('[class*="ruCls_sub_condition"]')){
				jQuery($filter_select_list).addClass('ruCls_sub_filter');
			}

			return $filter_select_list;
		},

		reset_add_choice_txt : function(parentDom){
			var txt = I18n.t('reports.add_new_condition');
			jQuery(parentDom).find("#addchoice p").text(txt).removeClass("muted");
			jQuery(parentDom).find("#addchoice").removeClass("max-condition");
		},

		add_dom: function(){
			// Adding a new Filter DOM element to the Filter Container
			if(setting.max_dom_size && this.dom_size >= setting.max_dom_size){
				var max_num = parseInt(setting.max_dom_size);
				var txt = "Only "+ max_num +" additional conditions are allowed";
				jQuery(parentDom).find("#addchoice p").text(txt).addClass("muted");
				jQuery(parentDom).find("#addchoice").addClass("max-condition");
				return false;
			}
			var r_dom = domUtil.getContainer(name);

			if(parentDom.startsWith("#sub_condition")) {
				var doms = jQuery(parentDom).find('select.ruCls_sub_filter');
			}

			var filterList = domUtil.get_filter_data(filter_data, 'null', doms);
			var $filter_select_list = domUtil.get_filter_list_dom(filterList, name);
			
			domUtil.disableNestedLevelSelect($filter_select_list);

			jQuery.data(r_dom, "inner")
				  .append($filter_select_list)
				  .append("<div />");

			var list_C = parentDom.startsWith("#sub_condition") ? jQuery(parentDom).find(">.rule_list") : jQuery(parentDom).find('#RuleList');
			r_dom.appendTo(list_C);

			if(!parentDom.startsWith("#sub_condition")) {
				this.dom_size++;
			}

			this.populateEmpty();
			domUtil.handle_and_operator();
		},

		// Used to Edit pre-population
      	feed_data: function(dataFeed){

			dataFeed.each(function(rule){
				try{
					var r_dom = domUtil.getContainer(name);
					var data_id = rule.name + itemManager.get();
					var subconditions = rule.subconditions;
                    var filterObj = hg_data.get(rule.name);

                    r_dom.addClass('cls-dom-type-' + filterObj.domtype);

                    var inner = jQuery("<div class='dependent'/>");
                    inner.append(FactoryUI.hidden("fieldtype", rule.fieldtype));

					if(rule['ci_type_id']){
						inner.append(FactoryUI.hidden("ci_type_id", rule['ci_type_id']));
				  		inner.append(FactoryUI.hidden("column_name", rule['column_name']));
				  		inner.append(jQuery("<input type='hidden' />").prop({ "name" : "level", "value" : rule['level'] }));
					}

					if(rule['ticket_type_id']){
						inner.append(FactoryUI.hidden("ticket_type_id", rule['ticket_type_id']));
				  		inner.append(FactoryUI.hidden("column_name", rule['column_name']));
				  		inner.append(jQuery("<input type='hidden' />").prop({ "name" : "level", "value" : rule['level'] }));
					}

					/* 
					 *	Default to 'is' operator (Backward compatibility : multi select for nested fields)
					 */ 
					rule['operator'] = rule['operator'] || 'is'; 
					
					if(rule['operator']){
						try{
							var opType = filterObj.operatortype;
							var selectCls = ['date_comparison', 'multi_select', 'timer_calendar_combo'].indexOf(opType) > -1 
												? (opType + ' operator select2') : ('operator select2');

							if(filterObj.domtype === "autocomplete_dropdown") {
                                selectCls = filterObj.domtype + ' operator select2';
							}

							var $select = FactoryUI.dropdown(operator_types.get(opType), "operator", selectCls, {'minimumResultsForSearch':'10'});
							$select.val(rule.operator);
							inner.append($select);
						}catch(e){}
					}

					if(rule['name'] === "set_nested_fields"){
						rule.name = rule['category_name'];
					}

					if(name === "event"){
						switch (filterObj.type) {
							case 1:
								if(filterObj['valuelabel'])
									inner.append(FactoryUI.label(filterObj['valuelabel'], 'fromto_text'));

								inner.append(conditional_dom(filterObj, data_id, name, rule, "value", 'select2 test_value_field ', {'minimumResultsForSearch':'10'}));
								break;
							case 2:
								var from_select = conditional_dom(filterObj, data_id, name, rule, "from", 'select2 test_from_field', {'minimumResultsForSearch':'10', 'formatResult':disableOtherSelectValue});
								var to_select = conditional_dom(filterObj, data_id, name, rule, "to", 'select2 test_to_field', {'minimumResultsForSearch':'10', 'formatResult':disableOtherSelectValue});
								inner.append(FactoryUI.label(event_lang['from'], 'fromto_text'))
	                  				.append(from_select)
                  					.append(FactoryUI.label(event_lang['to'], 'fromto_text'))
                  					.append(to_select);
								break;
						}
					} else{
						var dom = null;
                        if(filterObj.domtype === "nested_multi_select") {
                        	var choices = filterObj.choices;
                        	if(choices && choices[0] && (choices[0][0] === '' || choices[0][0] === '0')){
                        		filterObj = formatNestedChoices(filterObj);
                        	}

							dom = conditional_dom(filterObj, data_id, name, rule, "value", 'select2', {'minimumResultsForSearch':'10'}, parentDom);
                        } else {
                            dom = conditional_dom(filterObj, data_id, name, rule, "value", 'select2', {'minimumResultsForSearch':'10'});
                        }
						inner.append(dom);
                	}

                	// Prepare attribute selection dropdown list
					var filterList = filter_data;
					var $filter_list_select =  domUtil.get_filter_list_dom(filterList, name, rule.name);
                    $filter_list_select.data('selection', rule.name);

					if($filter_list_select.find(":selected").data("unique_action") === true) {
						selectedOptionList.set(rule.name, true);
						$filter_list_select.data("prevValue", rule.name);
					}

					domUtil.disableNestedLevelSelect($filter_list_select);

					// Attach attribute dropdown to the container, followed by the dependent (operator & value dropdowns)
					jQuery.data(r_dom, "inner")
						.append($filter_list_select)
						.append(inner);

					// Attach to parent
					var list_C = jQuery(parentDom).find(setting.rule_dom);
					r_dom.appendTo(list_C[0]);

					// For autocomplete types
					postProcessCondition(filterObj, data_id, rule);

					if(subconditions){
						for(var i in subconditions) {
                            if (subconditions.hasOwnProperty(i)) {
                                var formObj;
                                var ele_id = "sub_condition_" + i;
                                var ele_text = r_dom.find('#sub_conditions_div select option[value ="' + i + '"]').text();
                                var ele = r_dom.find('#' + ele_id);
                                window.cache_arr.set(i, subconditions[i]["choices"]);

                                // NMS
                                _.each(subconditions[i]["choices"], function (choice) {
                                    if (choice.domtype === 'nested_multi_select') {
                                        window.cache_arr.get('nested_multiple_select_filter_data')[choice.name] = formatNestedChoices(choice);
                                    }
                                });

                                if (ele.length === 0) {
                                    ele = jQuery("<div>").attr("id", ele_id).addClass('conditionset pos-rel subconditions');
                                    ele.attr('data-id', i);
                                    ele.append(jQuery("<div>").addClass("rule_list"));
                                    r_dom.append(ele);
                                }
                                var sub_rule = domUtil.add_sub_condition(ele, ele_text, ele_id, i, subconditions[i]["choices"], subconditions[i]["edit_data"]);

                                //To form json for subconditions during edit case
                                formObj = jQuery('#' + ele_id).parents("form:first");
                                sub_rule.get_filter_list('json', formObj);
                            }
						}
					}

					// level0 generated by now, now generate nested child levels
                    if(filterObj.domtype === "nested_multi_select") { 
						if(_.size(rule['nested_rules']) > 0) {

							var triggerClick = function(triggerClass, rule, level, timeout) {
								var timerRef = setTimeout(function() {
									r_dom.find(triggerClass).trigger('click', rule['nested_rules'][level]);
									clearTimeout(timerRef);
								}, timeout);
							};
							
							rule['nested_rules'][0] && triggerClick('.nested_sub_conditions_div_trigger', rule, 0, 50); // generate level1

							rule['nested_rules'][1] && triggerClick('.nested_sub_conditions_div_level1_trigger', rule, 1, 250); // generate level2
						}
                    }
				}catch(e){}
			});
			domUtil.handle_and_operator();

			if(!parentDom.indexOf('sub') > -1){
				this.dom_size = dataFeed.size();
			}
    	},

        populateEmpty: function(){
      		jQuery(parentDom).find(setting.empty_dom).toggle(this.dom_size < 1);
		},

		refresh_list: function(){
        	jQuery(parentDom).find(setting.rule_dom).empty();
        	hidden_.remove();
        	this.dom_size = 1;
		},

		get_filter_list: function(_type, c_form){
			var serialArray	= jQuery(c_form).serializeArray(),
				serialHash		= $H(),
				setValue		= [],
				tempConstruct	= $H(),
				type			= _type || "object",
				flag			= false;

			serialArray.each(function(item){
				if(item.name === name || flag){
					if(!serialHash.get(name)) {
                        serialHash.set(name, $A());
                    }
					if(item.value === 'start'){
						tempConstruct = $H();
						flag = true;
					}
					else if (item.value === 'end'){
					  if(tempConstruct.size()) {
                          serialHash.get(name).push(tempConstruct.toObject());
                      }
                      flag = false;
					}
					else if(item.value !== -2){
						var split_words = item.name.match(/(.*)\[(.*)\]/m);

						if(split_words !== null){
							var hash_name = split_words[1];
							var hash_key = split_words[2];
							var currentHash = tempConstruct.get(hash_name) || {};
							currentHash[hash_key] = item.value;
							tempConstruct.set(hash_name, currentHash)
						}else if(item.name!== 'name' //Hack for set_nested_fields
							&& tempConstruct.get(item.name)){

							var group_item = tempConstruct.get(item.name);
							if(group_item instanceof Array)
								group_item.push(item.value);
							else
								group_item = [group_item, item.value];

							tempConstruct.set(item.name, group_item);
						} else {
							if(item.name === "value" && !isNaN(parseInt(item.value)) && item.value.indexOf(",") !== -1){
								//Case for hidden input multiselect (to convert comma separated string to array of values)
								item.value = item.value.split(",");
							}
							tempConstruct.set(item.name, item.value);
						}
					}
				}
			});

			var current_filter = [],
				save_data	    = [];

			current_filter = serialHash.get(name);

			jQuery(current_filter).each(function(index, item){
				if(item.name === "service_item"){
					item.subconditions = {};
					var val  = [];
					if(typeof item.value === "string") {
                        val.push(item.value);
                    }else {
                        val = item.value;
                    }
					var obj = {};
					jQuery(val).each(function(subindex, subitem){
						var name = "sub_condition_" + subitem;
						var sub_data = name + "_data";
						obj[subitem] = jQuery('[name ='+ sub_data +' ]').val();
					});
					item.subconditions = obj;
				}
			});

            /**
			 * 	FIELDTYPE : nested_field | default_category
			 *
			 * 	Filling 'nested_rules' attribute manually
			 */
			var nestedFieldOrDefaultCategoryItems = _.filter(current_filter, function(filter){ return ["nested_field", "default_category"].indexOf(filter.fieldtype) > -1; });
			_.each(nestedFieldOrDefaultCategoryItems, function(item) {

				var filterObj = window.cache_arr.get('nested_multiple_select_filter_data')[item.name];
				if(filterObj) {
                    var nestedRules = $A();

                    var match = current_filter.find(function(data){ return data.name === item.name });
                    match['rule_type'] = current_filter['rule_type'] || 'nested_rule';
                    match['column_name'] = filterObj['column_name'];

                    // Extracts the value corresponding to the given ids and aggregates them as 'pick_val' property in the source object
                    var setPickValues = function(data) {
                        if(!data) return;

						var name = data['name'];
                       	var value =  domUtil.toArray(data['value']);
						var cacheObj = window.cache_arr.get(name) || window.cache_arr.get('nested_multiple_select_filter_data')[name];
						
						var pickVal = [];
						cacheObj && _.each(cacheObj.choices, function(choice) { value.indexOf(choice['name']+'') > -1 && pickVal.push(choice['value']); });
                        pickVal = (pickVal.length === 1) ? pickVal[0] : pickVal;

                        data['label'] = cacheObj['value'];
						data['pick_val'] = pickVal;
					};

                    // Returns value from the given sub condition's hidden input element, as prototypeJS.Hash object
                    var getValues = function(tag){
						var nestedField = filterObj['nested_fields'][tag];

						// added 'void 0' check to avoid $H() generating string methods, since val() can be ''
						var val = jQuery("input[type=hidden][name=sub_condition_" + nestedField['name'] + "_data]").val() || void 0; 
						if(val) {
							val = JSON.parse(val);
							val = _.isArray(val) ? val[0] : val;
							
							val['column_name'] = nestedField && nestedField['column_name'];

							// remove 'nested_rules' for each level child [ setting value to 'undefined' is better than 'delete' in terms of performance ]
							val['fieldtype'] = void 0; 

							// update 'pick_val' for each level child
							setPickValues(val);
						}
						return new $H(val);
					};

                    // Prepare 'nested_rules' property
					var l1 = getValues('subcategory');
					var l2 = getValues('items');

					if(l1.keys().length) {
						nestedRules.push(l1.toObject());
						l2.keys().length && nestedRules.push(l2.toObject());
					}

					if(nestedRules.length) {
                        match['nested_rules'] = nestedRules.fs_toJSON();
                    }

					// update 'pick_val' for the parent
					setPickValues(match);
				}
			});

			if(current_filter && current_filter.length !== 0){
				save_data = (type !== 'json') ? current_filter.toObject() : current_filter.fs_toJSON();
			}

			hidden_.val(save_data);
			this.populateEmpty && this.populateEmpty();
			return save_data;
		},

		init: function(){
			filter_data.each(function(item) {
                if (item.value !== undefined) {
                    item.value = unescapeHtml(item.value)
                }
                else {
                    jQuery.each(item, function (i, game_category) {
                        jQuery.each(game_category, function (j, game_option) {
                            game_option.value = unescapeHtml(game_option.value)
                        })
                    })
                }
			});

			domUtil.add_to_hash(filter_data);
			if(setting.init_feed.size()){
				domUtil.feed_data(setting.init_feed);
			} else if((parentDom === "#dateDOM" || parentDom === "#ciDOM"  || parentDom === "#ticketDOM" || parentDom.startsWith("#sub_condition")) && setting.init_feed.size() === 0){
				domUtil.add_dom();
			}

			this.populateEmpty();
		},

		// Nested multi select -  disable level1 & level2 attribute select element
		disableNestedLevelSelect: function($select) {
			var currentLevel = options['currentLevel'];
			(currentLevel+1 > 0) && $select.addClass('disabled-item');
		},

		// Aggregates choices from multiple parents into a single list of name,value pairs
         getLevelChoices: function(choices, result) {

			if(!_.isArray(choices))
				return result;

			// Include separating headers in case of choices from multiple parents
			var includeHeader = _.size(choices) > 1;
			var addSeparator = function (choice) {
				var hasHeader =  _.size(_.find(choice.children, function(c){ return c.name === -2;})) > 0;
				!hasHeader && includeHeader && _.size(choice.children) && choice.children.unshift({ name: -2, value: choice.value, cls: 'disabled header-row'});
			};

			_.each(choices, function (choice) {
				if(choice.name !== '-1') { // skip 'None' as parent choice
                    addSeparator(choice);
                    _.each(choice.children, function (child) {
                        if (child.name !== '-1') { // skip 'None' value from every parent's choices
                            result.push({name: child.name, value: child.value, cls: child.cls});
                        }
                    });
                }
			});

			result.unshift({name: '-1', value: I18n.t('reports.none')}); // add 'None' explicitly as first item of the combined result list
            return result;
        },

        // Nested multi select - get next level choice elements
        // $el :'level0 trigger' / 'level1 trigger'
        getNextNestedLevelChoices: function($el) { 

        	var hasLevel1Class = $el.get(0).className.indexOf('level1') > -1;
            var currentLevel = hasLevel1Class ? 1 : 0;

			var parentAttr = $el.parents('fieldset').last().find('select.ruCls_filter').data('selection');
			var parentFilterData = window.cache_arr.get('nested_multiple_select_filter_data')[parentAttr];

			if(!parentFilterData) { // nested multi select inside service request subconditions
				var className = $el.closest('fieldset')[0].className;
				parentAttr = $el.parents('fieldset[class='+ className +']').last().find('select.ruCls_sub_filter').first().data('selection');
				parentFilterData = window.cache_arr.get('nested_multiple_select_filter_data')[parentAttr] || window.cache_arr.get(parentAttr);
			}

			// (current level: 0, next level : 1)
			var selectedLevel0Parents = $el.parents("fieldset").find('.controls .dependent .nested_sub_conditions_div select').val();
			selectedLevel0Parents = domUtil.toArray(selectedLevel0Parents);
			var existsInLevel0 = function(data) { return selectedLevel0Parents.indexOf(data.name+'') > -1; };
			var selectedLevel0Choices = parentFilterData && _.filter(parentFilterData.choices, existsInLevel0);

			// (current level: 1, next level: 2)
            if(currentLevel === 1) {
                var level0Name = parentFilterData && parentFilterData['nested_fields']['subcategory']['name'];

                var selectedLevel1Parents = $el.closest('fieldset').parents('fieldset')
                			.find('#sub_condition_' + level0Name + ' .controls .dependent .nested_sub_conditions_div_level1 select').val();
                selectedLevel1Parents =  domUtil.toArray(selectedLevel1Parents);
                var notExistsInLevel1 = function(item){ return selectedLevel1Parents.indexOf(item.name+'') === -1; };

                // extract choices for level2 based on the current level1 selections from the parent(level0) selections 
                var selectedLevel1Choices = _.compact(
                								_.map(selectedLevel0Choices, function(data) {
                									var validChildren, res;
													return (res = domUtil.flatten(
																_.compact((validChildren = _.reject(data.children, notExistsInLevel1)) 
																	&& validChildren.length && validChildren)
															)) && res;
												})
											);
                selectedLevel1Choices = _.isArray(selectedLevel1Choices[0]) ? domUtil.flatten(selectedLevel1Choices) : selectedLevel1Choices;
            }

            return (selectedLevel1Choices || selectedLevel0Choices);
		},

		// Nested multi select - Returns whether the next level has choices or not based on the given trigger element
		hasChildChoices: function($trigger) {
			if(!_.size($trigger)>0 ) return false;

			var choices = domUtil.getNextNestedLevelChoices($trigger);
			var hasChildChoices = domUtil.flatten(_.pluck(choices, 'children')).length > 0;
			return hasChildChoices;
		},

    	// Flattens a multidimensional array into a single dimension array
		flatten: function(arr) { return arr && Array.isArray(arr) ? [].concat.apply([], arr.map(domUtil.flatten)) : arr; },

		// Returns the given value as array
		toArray: function(val) { return val ? (!Array.isArray(val) ? [val] : val) : [];  }
	};
	
	// Public Methods and Attributes
	var pub_Methods = {		
		add_filter: domUtil.add_new_filter,
		get_filter_list: domUtil.get_filter_list,
		get_size: (domUtil.dom_size - 1),
		refresh_list: domUtil.refresh_list
	};	 

	// Applying Events, filters and actions on Window ready initialization

    /**
	 *  Constructor: init
     */
	function init(){

		hidden_ = jQuery('[name="'+ name + "_data" +'"]');
		if(hidden_.length === 0) {
            hidden_ = jQuery('<input type="hidden" name="' + name + '_data' + '" value="" />').prependTo(parentDom);
        }

        /**
		 * 	Form submit event handler
         */
		jQuery(parentDom).parents('form:first').submit(function(){
			if(parentDom ==='#actionDOM'){
				jQuery('textarea.note-action-desc , textarea[name = email_body] ').each(function(){ this.value = escapeHtml(this.value)});
				removeIfConditionMatches(jQuery("input[name=need_authentication]:checked").val(), undefined, jQuery(".credentials"));
				removeIfConditionMatches(jQuery("input[name='content_layout']:checked").val(), 1, jQuery(".edit2"), jQuery(".edit1"));
				removeIfConditionMatches(jQuery("select[name=request_type]").val(), 1, jQuery('.request_content'));
				removeIfConditionMatches(jQuery("select[name=request_type]").val(), 5, jQuery('.request_content'));
				removeIfConditionMatches(jQuery(".api_webhook").attr("style"), "display: none;", jQuery('.api_webhook'), jQuery('.user_pass_webhook'));
			}
			else if(parentDom === "#filterDOM"){
				// HACK FOR NESTED FIELDS. NEED TO ITERATE X NUMBER OF TIMES FOR EACH CONDITIONSET TO KEEP THE INFO IN SYNC WITH filter_data
				var index=0;
				var element_to_trigger;
				var times_to_iterate=0;
				var condition_sets = jQuery("#RuleList > fieldset > .conditionset");
				condition_sets.each(function(index,condition_set){
					times_to_iterate = jQuery(condition_set).find(".cls-dom-type-nested_multi_select .nested_sub_conditions_div_level1_trigger").length + jQuery(condition_set).find(".cls-dom-type-nested_multi_select .nested_sub_conditions_div_trigger").length;
					for(index=0; index < times_to_iterate; index++){
						element_to_trigger = jQuery(condition_set).find(".cls-dom-type-nested_multi_select:last select:last");
						element_to_trigger.length && element_to_trigger.trigger("change");
					}
				});
			}
		  domUtil.get_filter_list('json', this);
		   // return false;
		});

        /**
		 *  'updateEvent' event handler
         */
		jQuery(parentDom+' .'+"ruCls_"+name).die('updateEvent').live('updateEvent', function(){

			jQuery(parentDom).find('select.ruCls_'+ name).each(function(index, ele){
				var current_val = jQuery(ele).val();

				if(jQuery(this).is('[class*="ruCls_sub_condition"]')){
					var subconditions = jQuery(this).closest('.rule_list').find('select.ruCls_sub_filter');
				}

				var filter_list = domUtil.get_filter_data(filter_data, current_val, subconditions);
				var new_list =  domUtil.get_filter_list_dom(filter_list, name);
				jQuery(ele).html(jQuery(new_list).html());

				//Multiple options with same value -1 creates a problem in select2
				if(current_val === -1)
					jQuery(ele).find("option:first").attr('selected','selected');
				else{
					jQuery(ele).select2({minimumResultsForSearch: 10}).select2('val', current_val);
				}
			});
		});

		// Binding Events to Containers

        /**
		 *  Filter on change action of attributes
		 *
		 *  param: 
		 *  	initFeed: Object - gets filled via the 'change' event propagation in edit mode
		 */
		jQuery(parentDom +' select.'+"ruCls_" + name).die("change").live("change", function(e, initFeed) {

			// remove all sub conditions when the attribute selection is changed
			if(!initFeed) { 
				domUtil.remove_sub_condition(this);
			}	

			var rule_drop = jQuery(this).next().empty().addClass('dependent');
			var $this = jQuery(this);

			$this.data('selection', this.value);

			if(this.value !== -1) {
				var hg_item = hg_data.get(this.value);
				var data_id = hg_item.name + itemManager.get();
				var alternate_item_name = (name === "filter")? "date": "filter";
				$this.trigger('updateEvent');

				$this.closest('fieldset').addClass('cls-dom-type-'+ hg_item.domtype);

				//To trigger other instance
				jQuery("#"+ alternate_item_name + "DOM .ruCls_"+ alternate_item_name).trigger('updateEvent');

				//Field type added for custom reports
				if(hg_item.fieldtype) {
					rule_drop.append(FactoryUI.hidden("fieldtype", hg_item.fieldtype));
				}
				if(hg_item.ci_type_id) {
					//For items that are generated through ci ajax call
					rule_drop.append(FactoryUI.hidden("ci_type_id", hg_item.ci_type_id));
					rule_drop.append(FactoryUI.hidden("column_name", hg_item.column_name));
					rule_drop.append(jQuery("<input type='hidden' />").prop({ "name" : "level", "value" : hg_item.level }));
				}
				if(hg_item.operatortype) {
					//Added a class for datepicker to add onchange events for reports
					var select_cls = (hg_item.operatortype === 'date_comparison' || hg_item.operatortype === 'multi_select' || hg_item.operatortype === 'timer_calendar_combo') ? hg_item.operatortype + ' operator select2' : 'operator select2';
					if(hg_item.domtype === "autocomplete_dropdown"){
						select_cls = hg_item.domtype + ' operator select2';
					}
					var $dropdown = FactoryUI.dropdown(operator_types.get(hg_item.operatortype), "operator", select_cls, {'minimumResultsForSearch':'10'});
					initFeed && $dropdown.val(initFeed['operator']);
					rule_drop.append($dropdown);
				}

				if($this.find(":selected").data("unique_action") === true) selectedOptionList.set($this.val(), true);
				if($this.data("prevValue") !== $this.val()) selectedOptionList.set($this.data("prevValue"), false);

				$this.data("prevValue", $this.val());
				if(name === "event") {
					switch (hg_item.type) {
						case 1:
							if(hg_item['valuelabel'])
								rule_drop.append(FactoryUI.label(hg_item['valuelabel'], 'fromto_text'));

							rule_drop.append(conditional_dom(hg_item, data_id, name, {value:'--'}, "value", 'select2 test_value_field ', {'minimumResultsForSearch':'10'}));
							break;
						case 2:
							var from_select = conditional_dom(hg_item, data_id, name, {from:'--'}, "from", 'select2 test_from_field', {'minimumResultsForSearch':'10', 'formatResult':disableOtherSelectValue});
							var to_select = conditional_dom(hg_item, data_id, name, {to:'--'}, "to", 'select2 test_to_field', {'minimumResultsForSearch':'10', 'formatResult':disableOtherSelectValue});

							rule_drop.append(FactoryUI.label(event_lang['from'], 'fromto_text'))
								.append(from_select)
								.append(FactoryUI.label(event_lang['to'], 'fromto_text'))
								.append(to_select);
							break;
					}
				}
				else{
					var dom = (hg_item.domtype === 'nested_multi_select')
                        	? conditional_dom(hg_item, data_id, name, initFeed, "value", 'select2', {'minimumResultsForSearch':'10'}, this)
                        	: conditional_dom(hg_item, data_id, name, null, "value", 'select2', {'minimumResultsForSearch': '10'}, this);

					rule_drop.append(dom);
				}
				postProcessCondition(hg_item, data_id);
			}
			domUtil.handle_and_operator();
		});

		// instead of checking ciDOM now commonly parentdom is added
		if(parentDom === "#ciDOM" || parentDom === "#ticketDOM") {
			function ajaxCall(){
				var val = jQuery(parentDom +' .dependent select:last').val();
				jQuery('#loading-box').show();

                var ajaxConfig = {
                    "#ciDOM": {
                        endpoint: "/itil/custom_reports/cmdb/fetch_cmdb_ci_type_property_set",
                        data_id: "ci_type_id"
                    },

                    "#ticketDOM": {
                        endpoint: "/itil/custom_reports/ticket/fetch_ticket_type_properties",
                        data_id: "ticket_type_id"
                    }
                };
                var ajaxConfigURl = ajaxConfig[parentDom];
                var ajaxURL = {};
                ajaxURL[ajaxConfigURl.data_id] = val;

                jQuery.ajax({
					url: ajaxConfigURl.endpoint,
					data: ajaxURL,
					type:'POST',
					success: function(){
						domUtil.reset_add_choice_txt("#filterDOM");
					}
				});
			}

			jQuery(parentDom + ' .dependent select:last').die("change").live("change", function(){
				if(jQuery("#cr_form").attr("action").indexOf("update_and_run_report") !== -1 && jQuery(this).attr('current_val')) {
					jQuery('#confirm_changes_link').click();
				}
				else{
					ajaxCall();
				}
			});

			jQuery('#confirm_changes_div-submit').die('click').live('click', function(){
				jQuery(parentDom + ' .dependent select:last').removeAttr('current_val');
				ajaxCall();
			});

			jQuery('#confirm_changes_div-cancel').die('click').live('click', function(){
				var ele = jQuery(parentDom + ' .dependent select:last');
				var current_val = ele.attr('current_val');
				ele.select2('val', current_val);
			});
		}

		var event_dom_arr = [
			parentDom +' .dependent select.timer_calendar_combo',
			parentDom +' .dependent select.multi_select',
			parentDom +' .dependent select.date_comparison',
			parentDom +' .dependent select.autocomplete_dropdown'
		];
		jQuery(event_dom_arr).each(function(index, item){
			jQuery(item).die("change").live("change", function(){
				var $this = jQuery(this);
				var onchange_val = $this.val();
				var item_val = $this.parent().prev().val();

				// get id of parent
				var id = $this.closest('.conditionset').data('id');
				var item = hg_data.get(item_val) || window.cache_arr.get(id);
				var data_id = item.name + itemManager.get();

				//For each onchange, previous values will be destroyed
				$this.nextAll().remove();
				var dom = null;
                if(item.domtype === 'nested_multi_select'){
                	$this.closest('.dependent').next('span.op').remove(); 					// remove 'AND' text for every operator change
                	$this.closest('fieldset').find('.conditionset.subconditions').remove(); // remove immediate children for every operator change

                    dom = conditional_dom(item, data_id, name, null, "value", 'select2', {onchange_val: onchange_val}, this);
                    $this.after(dom);
                    dom.find('select').trigger('change');
                }else{
                    dom = conditional_dom(item, data_id, name, null, "value", 'select2', {onchange_val: onchange_val} );
                    $this.after(dom);
                }
			});
		});

        /**
		 *  Filter select field (that follows the operator field) change event handler
		 */
		jQuery(parentDom).find('select, :text').die('change').live("change",function(){

			// remove immediate children for every value selection change
            jQuery(this).closest('fieldset').find('.conditionset.subconditions').remove(); 

			var formObj = jQuery(parentDom).parents('form:first');
			setting.onRuleSelect.apply(this, [this, domUtil.get_filter_list('json', formObj), formObj]);

			if(jQuery(this).next().is('#sub_conditions_div')){
				domUtil.rerender_charts();
			}
		});

        /**
         * 	Rule addition handler
         */
		jQuery(ADD_DOM).unbind('click').bind("click", function(){
			domUtil.add_dom();
		});

        /**
		 * 	Rule deletion handler
		 */
		jQuery(parentDom+' .delete').die('click').live("click", function(){
            var formObj = null;
			if(domUtil.dom_size && domUtil.dom_size <= 5){
				domUtil.reset_add_choice_txt(parentDom);
			}
			var filter = jQuery(this).parent();
			selectedOptionList.set(filter.find("select.ruCls_filter, select.ruCls_action, select.ruCls_event").val(), false);

			if(setting.subcondition_remove){
				var sub_condition_select = jQuery(filter.parents("fieldset").find('#sub_conditions_div select'));
				if(sub_condition_select.length !== 0){
					var existing_val_arr = sub_condition_select.val();
					if(existing_val_arr.length === 1){
						filter.parents("fieldset").find("fieldset.addchoice").hide();
					}
					filter.parents('.conditionset')[0].remove();
					// domUtil.dom_size--;
				}
				formObj = jQuery(parentDom).parents('form:first');
				setting.onRuleSelect.apply(this,[this,domUtil.get_filter_list('json', formObj),formObj]);
			} else {
				var $subconditions = filter.closest('.subconditions');
				if($subconditions.find('fieldset').length == 1){
					$subconditions.find('.ficon-subarrow').remove();
					$subconditions.find('#title').remove();
				}
				if(filter.find('select.ruCls_filter').val() === "service_item" && filter.find('select.operator').val() === "is"){
					domUtil.rerender_charts({delete: true});
				}

				// nested multi select - remove till closest level-1/level-2 div (mainly to remove the hidden input with redundant value)
				var $levelSub = filter.closest("[class*='level-']");
				filter = $levelSub.length > 0 ? $levelSub : filter;

				filter.remove();
				domUtil.validateNestedMultiSelectAddButtons();

				if(!jQuery(this).next().find('select.ruCls_sub_filter').length){
					domUtil.dom_size--;
				}

				domUtil.trigger_update_events();
				formObj = jQuery(parentDom).parents('form:first');
				setting.onRuleSelect.apply(this,[this,domUtil.get_filter_list('json', formObj),formObj]);
				domUtil.handle_and_operator();
			}
		});

        /**
		 * 	Sub condition add event handler
         */
		jQuery("#sub_conditions_trigger").die("click").live("click", function(){
			var $this = jQuery(this);
			var select_ele = jQuery(this).prev();

			if(jQuery(select_ele).val() !== "-1"){
				$this.addClass("disabled");
				if($this.parents("fieldset").find("fieldset.addchoice").length === 0){
					var $fieldset = jQuery("<fieldset>").addClass("addchoice subcondition_add").attr({"data-toggle": "dropdown"});
					var $ul = domUtil.add_sub_dropdown(select_ele);
					$fieldset.append(jQuery("<i>")
							.addClass("rounded-add-icon add pull-left"))
							.append(jQuery("<p>").text("Add new sub condition"))
							.append(jQuery("<i>").attr({"data-toggle": "dropdown"}).addClass("dropdown-toggle ficon-caret-down"))
							.append($ul);
					$this.parents("fieldset").append($fieldset);
				}
				else{
					$this.parents("fieldset").find("fieldset.addchoice").show();
				}
			}
		});

        /**
		 * 	Adds nested multi-select sub condition : '+' icon click handler for both level0 & level1 rows
		 */
        jQuery(".nested_sub_conditions_div_trigger, .nested_sub_conditions_div_level1_trigger").die("click").live("click", function(e, initFeed){

            var $this = jQuery(this);
            var select_ele = jQuery(this).prev();
            $this.addClass('disabled');

            var hasLevel1Class = $this.get(0).className.indexOf('level1') > -1;
            var currentLevel = hasLevel1Class ? 1 : 0;

			var parentAttr = $this.parents('fieldset').last().find('select.ruCls_filter').first().data('selection');
			var parentFilterData = window.cache_arr.get('nested_multiple_select_filter_data')[parentAttr];

			if(!parentFilterData) { // nested multi select inside service request subconditions
				var className = $this.closest('fieldset')[0].className;
				parentAttr = $this.parents('fieldset[class='+ className +']').last().find('select.ruCls_sub_filter').first().data('selection');
				parentFilterData = window.cache_arr.get('nested_multiple_select_filter_data')[parentAttr] || window.cache_arr.get(parentAttr);
			}

			// parent
			var parentNestedFields = parentFilterData && parentFilterData['nested_fields'];

			// next level
			var nextLevelAttr = (currentLevel === 0) ? parentNestedFields['subcategory'] : (currentLevel === 1 ? parentNestedFields['items'] : {});
			
			// skip constructing next level dom since no next level attribute found
			if(_.size(nextLevelAttr) === 0) 
				return;
			
			var nextLevelName = nextLevelAttr['name'] && nextLevelAttr['name'].toLowerCase();
			var nextLevelLabel = nextLevelAttr['label'];

			// prepare next level child
			var $fieldset = jQuery(this).closest("fieldset");
			var val = nextLevelName;
			var eleId = "sub_condition_" + val;
			var $el = $fieldset.find('#' + eleId);
			if($el.length === 0){
				$el = jQuery('<div>')
						.attr({'id': eleId, 'data-id': val})
						.addClass('conditionset pos-rel subconditions level-' + (currentLevel+1)); // currentLevel+1 indicates the new next level
				$el.append(jQuery('<div>').addClass("rule_list"));
				$fieldset.append($el);
			}

			// Extract choices from the parent object
			var choices = domUtil.getNextNestedLevelChoices($this);

			// Prepare choices for the next level
			var levelChoices = domUtil.getLevelChoices(choices, []);

			var levelObject = {
				name: nextLevelName,
				value: nextLevelLabel,
				domtype: parentFilterData['domtype'],
				fieldtype: parentFilterData['fieldtype'],
				operatortype: parentFilterData['operatortype'],
				choices: levelChoices,
				currentLevel: currentLevel,
				nested_fields: parentFilterData['nested_fields']
			};

			window.cache_arr.set(nextLevelName, levelObject);

			if(_.size(levelChoices) > 0) {
				var context = $this.closest('.controls').find('select[class^="ruCls_"]');
				domUtil.add_nested_sub_condition.call(context, $el, eleId, val, [levelObject], (initFeed ? [initFeed] : null), currentLevel);
			}

			if(initFeed) { // trigger for saving the initFeed values (of level1, level2) in the hidden input
				var formObj = jQuery(parentDom).parents('form:first');
				domUtil.get_filter_list('json', formObj);
			}

			if(!initFeed || (initFeed && currentLevel == 1)) {
				var timerRef = setTimeout(function () {
					// trigger 'change' event for the new child row select element
					$this.closest('fieldset').find('#sub_condition_' + nextLevelName + ' select.ruCls_sub_condition_' + nextLevelName)
											 .trigger('change', (initFeed ? [initFeed] : null));
					clearTimeout(timerRef);
				}, 0);
			}
        });

        /**
		 * 	Sub conditions - floating add menu list item click handler
         */
		jQuery("fieldset.addchoice ul.dropdown-menu li a").die("click").live("click", function(){

			jQuery(this).parents('fieldset').find('p').text('Add new sub condition');
			var fieldset = jQuery(this).parents("fieldset.open");
			var val = jQuery(this).data("value");
			if( val === -1) return false;
			var ele_id = "sub_condition_"+ val;
			var ele_text = jQuery(this).text();
			var ele = fieldset.find('#'+ele_id);
			if($(ele).find('>.rule_list').find('>fieldset').length === 4){
				jQuery(this).parents('fieldset').find('p').text('Only 4 sub conditions can be added for a service item');
				return false;
			}

			var data = window.cache_arr.get(val);
			if(ele.length === 0){
				ele = jQuery("<div>").attr("id", ele_id).attr('data-id',val).addClass('conditionset pos-rel subconditions');
				ele.append(jQuery("<div>").addClass("rule_list"));
				jQuery(this).parents("fieldset.addchoice").before(ele);
			}
			if(data){
				domUtil.add_sub_condition(ele, ele_text, ele_id, val, data);
			}
			else{
				ele.addClass("loading-box");
				jQuery.ajax({
				url: "/itil/custom_reports/ticket/fetch_service_item_filters",
				type: 'POST',
				data: { mod: "catalog_item", item_id: val },
				success: function(response){
					 window.cache_arr.set(val, response);
					 // NMS
					 _.each(response, function(res) {
					 	if(res.domtype === 'nested_multi_select') {
					 		window.cache_arr.get('nested_multiple_select_filter_data')[res.name] = formatNestedChoices(res);
					 	}
					 });
					 ele.removeClass("loading-box");
					 domUtil.add_sub_condition(ele, ele_text, ele_id, val, response);
				}
				});
			}
		});

        /**
		 *	Nested multi select - Level0 & Level1 value selection change event handler
         */
        jQuery('.nested_sub_conditions_div select, .nested_sub_conditions_div_level1 select').die('change').live('change', function(){
            var $this = jQuery(this);
            var values = $this.val();
            var $trigger = $this.siblings("[class^='nested_sub_conditions_div_']");
            var $addChoice = $this.parents(".controls").nextAll(".addchoice");

            // enable plus icon ?
            !values && $addChoice.hide();
            if(!values || (values && values.length === 0)) {
                $trigger.addClass("disabled");
            }
            else {
                $addChoice.is(":visible") ? $trigger.addClass("disabled") : $trigger.removeClass("disabled");
            }

            domUtil.hasChildChoices($trigger) ? $trigger.removeClass("disabled") : $trigger.addClass("disabled");
        });

        /**
		 * Sub conditions - Value selection change event handler
         */
		jQuery('#sub_conditions_div').find('select').die('change').live('change', function(){
			var $this = jQuery(this);
			var values = $this.val();
			var $sub = $this.siblings("#sub_conditions_trigger");
			var $addChoice = $this.parents(".controls").nextAll(".addchoice");

			// enable plus icon ?
			!values && $addChoice.hide();
			if(!values || (values && values.length === 0)) {
				$sub.addClass("disabled");
			}
			else {
				$addChoice.is(":visible") ? $sub.addClass("disabled") : $sub.removeClass("disabled");
			}

			$this.parents('fieldset').find('.conditionset').each(function(index, item){
				var id = jQuery(item).attr('id').split("_")[2];
				if(jQuery.inArray(id, values) === -1){
					jQuery(item).remove();
				}
			}).trigger('change');

			// re-render charts ?
			var operator_val = $this.closest('fieldset').find('select[name="operator"]').val();
			if(operator_val === "is"){
				domUtil.rerender_charts();
			}

			domUtil.update_sub_dropdown(this);
		});

		domUtil.init();

		//For new case
		if((name ==="ci" || name === "date" || name === "ticket_type") && setting.init_feed.length === 0){
			jQuery(parentDom+' .'+"ruCls_"+name).change();
		}

		if(setting.init_feed.length !== 0 && name === "filter"){
			//Edit case custom event trigger
			setTimeout(function(){
				domUtil.trigger_update_events();
			}, 1000);
		}
	}

	init();

    setTimeout(function(){
        jQuery('.select2-container.monthselect, .select2-container.yearselect').select2('destroy');
    },500);

    return pub_Methods;
};