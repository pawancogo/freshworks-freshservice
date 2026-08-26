var CONDITION_OPERATORS = {
	text: [
	    "is",
	    "is_not",
	    "contains",
	    "does_not_contain",
	    "starts_with",
	    "ends_with",
	    "is_empty",
	    "is_not_empty",
	],
	paragraph: [
	    "is",
	    "is_not",
	    "contains",
	    "does_not_contain",
	    "starts_with",
	    "ends_with",
	],
	choicelist: [
	    "is",
	    "is_not",
	    "includes",
	    "does_not_include",
	    "is_empty",
	    "is_not_empty",
	],
	nestedlist: [
	    "is",
	    "is_not",
	    "includes",
	    "does_not_include",
	    "is_empty",
	    "is_not_empty",
	],
	numeric: [
	    "is",
	    "is_not",
	    "greater_than",
	    "less_than",
	    "greater_than_or_eql",
	    "less_than_or_eql",
	    "is_empty",
	    "is_not_empty",
	],
	date: ["is_in_the_range"],
	checkbox: ["is"],
	multiselect_choicelist: [
	    "includes",
	    "does_not_include",
	    "is_empty",
	    "is_not_empty",
	],
	ws_operator_list: ["includes", "does_not_include"],
    };
    
var SEARCHABLE_FIELDS = {
	change: [
	    "agent",
	    "department_id",
	    "department_ids",
	    "impacted_services",
	    "requester_id",
	    "requesters",
	    "assets",
	    "agents",
	    "departments",
	    "all_users",
	    "locations",
	],
	problem: [
		'department_id'
	]
    };

var businessHours = [{
        "value": false,
        "type": I18n.t("js_translations.ola_policy.business_time")
    }, {
        "value": true,
        "type": I18n.t("js_translations.ola_policy.calendar_time")
    }];
    
var  escalationUnit = [{
        "unit": I18n.t("js_translations.ola_policy.before_oneweek"),
        "value": -605700
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_threeday"),
        "value": -260100
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_twoday"),
        "value": -173700
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_day"),
        "value": -87300
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_twelve"),
        "value": -44100
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_eight"),
        "value": -29700
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_four"),
        "value": -15300
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_two"),
        "value": -8100
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_one"),
        "value": -4500
    },
    {
        "unit": I18n.t("js_translations.ola_policy.before_half"),
        "value": -2700
    },
    {
        "unit": I18n.t("js_translations.ola_policy.immediately"),
        "value": 0
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_half"),
        "value": 1800
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_one"),
        "value": 3600
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_two"),
        "value": 7200
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_four"),
        "value": 14400
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_eight"),
        "value": 28800
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_twelve"),
        "value": 43200
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_day"),
        "value": 86400
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_twoday"),
        "value": 172800
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_threeday"),
        "value": 259200
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_oneweek"),
        "value": 604800
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_twoweek"),
        "value": 1209600
    },
    {
        "unit": I18n.t("js_translations.ola_policy.after_onemonth"),
        "value": 2592000
    }
    ];
    
var   defaultEmailToChoices = [{
        id: 0,
        name: I18n.t('js_translations.ola_policy.assigned_agent'),
        type: 'agent'
    }, {
        id: -1,
        name: I18n.t('js_translations.employee_onboarding.base_actors.reporting_manager'),
        type: 'agent'
    }
];

var resolutionUnit = [{
        "unit": I18n.t("js_translations.ola_policy.minutes"),
        "value": 60
    },
    {
        "unit": I18n.t("js_translations.ola_policy.hours"),
        "value": 3600
    },
    {
        "unit": I18n.t("js_translations.datetimepicker.days"),
        "value": 86400
    },
    {
        "unit": I18n.t("js_translations.ola_policy.months"),
        "value": 2592000
    }
    ];
    
var  resolveOptions = {
        '2592000': 12, // 12 months
        '86400': 365, // 365 days
        '3600': 8760, //24 * 365 hrs
        '60': 525600 // 60 * 24 * 365 mins
    };
    
var inverseTimeUnits = {
        60: 1,
        3600: 2,
        86400: 3,
        2592000: 4
    };
    
    var moduleMap = {
	change: {
		apiPath: "/change_sla_policies",
		resKey: "sla_policy",
		title: I18n.t("js_translations.workflow_apps.change"),
		urlHash: 'changes'
	},
	problem: {
		apiPath: "/problem_sla_policies",
		resKey: "sla_policy",
		title: I18n.t("js_translations.workflow_apps.problem"),
		urlHash: 'problems'
	}
};

var priorityMap = {
	1: { name: 'Low', translatedText: I18n.t('js_translations.ticket_alerts.priority.low') },
	2: { name: 'Medium', translatedText: I18n.t('js_translations.ticket_alerts.priority.medium') },
	3: { name: 'High', translatedText: I18n.t('js_translations.ticket_alerts.priority.high') },
	4: { name: 'Urgent', translatedText: I18n.t('js_translations.ticket_alerts.priority.urgent') },
};

var  timeUnits = {
        1: 60,
        2: 3600,
        3: 86400,
        4: 2592000
    };

var defaultSlaTargets = [{
	override_bhrs: false,
	escalation_enabled: true,
	resolution_time: 15,
	resolution_time_unit: 1,
	priority: 4

},
{
	override_bhrs: false,
	escalation_enabled: true,
	resolution_time: 15,
	resolution_time_unit: 1,
	priority: 3

},
{
	override_bhrs: false,
	escalation_enabled: true,
	resolution_time: 15,
	resolution_time_unit: 1,
	priority: 2

},
{
	override_bhrs: false,
	escalation_enabled: true,
	resolution_time: 15,
	resolution_time_unit: 1,
	priority: 1

}];

var defaultEscalation = { resolution: [{ class: 'hide' }, { class: 'hide' }, { class: 'hide' }, { class: 'hide' }] };

(function($) {
	var url = window.location.href,
		queryParams = new URLSearchParams(window.location.search),
		editSla = url.indexOf('/edit') > -1,
		cloneSla = url.indexOf('?clone_id=') > -1,
		responseData = {}, 
		conditionDataSource=[],
		escalationMetaData = null,
		emailToInput, policyWorkspaceId, policyMeta = {}, lookupFields = {};
		
	function init() {
		policyWorkspaceId = url.split('/ws/')[1];
		policyWorkspaceId = (policyWorkspaceId && policyWorkspaceId.split('/')[0]) || 1;
		
		if(editSla || cloneSla) {
			var policyId = editSla ? url.split('/').slice(-2, -1) : queryParams.get('clone_id');
			privateApiAjax({
				type: 'GET',
				url: API_V2_PATH + ESM_UTILS.url_generator(
					policyWorkspaceId,
					moduleMap[selectedModule].apiPath + "/" + policyId
				    ),
				success: function (response) {
					var selectedPolicy = response[moduleMap[selectedModule].resKey];
					selectedPolicy.is_default = cloneSla ? false : selectedPolicy.is_default;
					escalationMetaData = response.meta.escalations_data;
					policyMeta = response.meta;
					loadFormPage(selectedPolicy);
				},
				error: function (err) {
					if(err.status ===  404) {
						window.location.href = '/404.html'
					}
					else {
						errorHandler(err);
					}
				}
			});
		}
		else {
			loadFormPage();
		}
	}
	
	function renderConditionWidget(data, savedCondition) {
		var searchableFields = SEARCHABLE_FIELDS[selectedModule].concat(Object.keys(lookupFields || {}));
		metaData = Object.assign({}, policyMeta);
		metaData.lookupFields = lookupFields;
		jQuery("#sla-filter-component").replaceWith(
		    '<div id="sla-filter-component"></div>'
		);
		jQuery("#sla-filter-component").conditionFilter({
		    fieldsJSON: data,
		    no_value_ops_list: ["is_empty", "is_not_empty"],
		    add_new_label: I18n.t(
			"js_translations.business_rules.add_condition"
		    ),
		    ops_list: CONDITION_OPERATORS,
		    set_data: savedCondition || [],
		    searchable_fields: searchableFields,
		    search_urls: {
			agent: "/search/autocomplete/agents?q=",
			department_id: "/search/autocomplete/departments?q=",
			department_ids: "/search/autocomplete/departments?q=",
			reporting_manager_id: "/search/autocomplete/requesters?q=",
			requester_id: "/search/autocomplete/requesters?q=",
			responder_id: "/search/autocomplete/itil_agents?q=",
			impacted_service_ids:
			    "/cmdb/items/itil_dialog_search.json?ci_type=" +
			    this.metaData.servicesCiType +
			    "&sSearch=",
		    },
		    meta_data: metaData,
		});
	    }
	
	function loadConditionData(savedCondition) {
		privateApiAjax({
		    url:
			API_V2_PATH +
			ESM_UTILS.url_generator(
				policyWorkspaceId,
				moduleMap[selectedModule].apiPath + "/filter_component_source_data?modules[]=" + selectedModule
			    ),
		    type: "get",
		    success: jQuery.proxy(function (response) {
			conditionDataSource = response;
			lookupFields = _.find(response, function(obj) {
				return obj.name == selectedModule
			}).lookup_fields || {};
			renderConditionWidget(response, savedCondition);
		    }, this),
		    error: errorHandler,
		});
	}
	
	function loadFormPage(selectedPolicy) {
		responseData = {
			sla_targets: defaultSlaTargets,
			escalations: defaultEscalation
		};
		
		var savedCondition = [];
		var formattedCond = [];

		if(selectedPolicy) {
			savedCondition = selectedPolicy.conditions.all || selectedPolicy.conditions.any
			
			if(savedCondition) {
				formattedCond =  savedCondition.map((condition) => ({
					name: condition.name,
                    			operator: condition.operator,
                    			value: condition.value,
                    			parent_name: condition.evaluate_on,
                		}));
			}
			
			var sla_targets =  selectedPolicy.sla_details
			var escalations = Object.values(selectedPolicy.escalations.resolution || {}) || [];
			
			for (var i = 0; i < escalations.length; i++) {
				if(escalations[i]) {
					time[i + 1] = escalations[i].time;
				}
			}
			while (escalations.length < 4) {
				escalations.push({
					class: 'hide'
				})
			}
			
			sla_targets.forEach(function(slaTarget) {
				slaTarget.resolution_time_unit = timeUnits[slaTarget.resolution_time_unit];
				slaTarget.resolution_time = Math.floor(slaTarget.resolution_time / slaTarget.resolution_time_unit) || 15;
			})
			responseData.sla_targets = sla_targets;
			responseData = Object.assign(responseData, selectedPolicy || {});
			responseData.escalations.resolution = escalations;
			if (cloneSla) responseData.name = I18n.t('js_translations.business_rules.copy_of') + " "+ responseData.name;

		}
		
		const template = HBSUtils.getTemplate('sla_policy/new')({
			actionVal: selectedPolicy && !cloneSla ? 'Update' :'Save',
			action: selectedPolicy && !cloneSla ? 'edit': 'new',
			data: responseData,
			business_hours: businessHours,
			escalation_unit:escalationUnit,
			resolution_unit: resolutionUnit,
			priorityMap,
			moduleName: moduleMap[selectedModule].title
		})

		$('.create-' + selectedModule + '-sla').html(template);

		$LAB.script(LAB_URL_LIST.sla_policy);
		 generateTogglebutton("#new-helpdesk-sla-policy");
		
		if(selectedPolicy) {
			if(selectedPolicy.conditions.all !== undefined){
				jQuery("#all_radio").attr('checked', 'checked');
			} 
			else {
				jQuery("#any_radio").attr('checked', 'checked');
			}
		}
		
		
		
		loadConditionData(formattedCond);
		for (var index = 1; index < 5; index++) {
			emailToInput = jQuery("input.select-dropdown.attendees-email#email-to" + index);
			var selectedAgentList = []
			if(selectedPolicy) {
				if (!escalations[index - 1].class) {
					escalations[index - 1].agents_id.each(function (agentId) {
						var agentObj = {
							id: agentId,
							type : 'agent'
						};
						
						if(agentId === 0 || agentId === -1) {
							const selectedAgent = defaultEmailToChoices.find(agent => agent.id === agentId);
							agentObj.name = selectedAgent.name;
						}
						else {
							agentObj.name =  escalationMetaData.agents[agentId];
						}
						
						selectedAgentList.push(agentObj);
					})
					escalations[index - 1].ag_list.each(function (groupId) {
						var grpObj = {
							id: groupId,
							name: escalationMetaData.groups[groupId],
							type : 'ag_list'
						};
						selectedAgentList.push(grpObj);
					})
					
					filteredChoice = defaultEmailToChoices.concat(selectedAgentList.filter(function (option) {
						return [0, -1, -2, -3].indexOf(option.id) == -1;
					}))
				} else {
				filteredChoice = defaultEmailToChoices.slice();
				}
				selectAgentOptions(emailToInput, filteredChoice, selectedAgentList);
			}
			else {
				selectAgentOptions(emailToInput, defaultEmailToChoices, selectedAgentList);
			}
		}
	}
	
	function selectAgentOptions(select_element, defaultEmailToChoices, selectedAgentList) {
		var isMSP = account_attributes.mode === 'msp';
		function reqOptions(state) {
			if (state.sep) {
				return '<span class="muted">' + state.text + '</span>'
			}
			if (!state.id && state.id !== 0) {
				return '<span class="cursor-default">' + state.text + '</span>'
			} else {
				return escapeHtml(state.name);
			}
		}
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
					if(!isMSP) {
						queryParams.workspace_id = responseData.workspace_id || policyWorkspaceId;
					}
					return queryParams
				},
				results: function (data) {
					var autocompleteText = I18n.t('js_translations.autocomplete_text');
					if((policyWorkspaceId || responseData.workspace_id) == globalWorkspaceId){
						autocompleteText = I18n.t('js_translations.autocomplete_text1');
					}
					_.filter(defaultEmailToChoices, function (item) {
						data.push({
							'id': item.id,
							'name': item.name
						});
					});
					data.push({
						'sep': true,
						'text': autocompleteText
					});
					return {
						results: data
					};
				}

			},
			initSelection: function (element, callback) {
				if (selectedAgentList != null) {
					if (selectedAgentList.class) {
						selectedAgentList = [];
					}
					callback(selectedAgentList);
				}
			},
			formatResult: reqOptions,
			formatSelection: reqOptions
		}).select2('val', []);
	}
	
	function generateTogglebutton(id) {
		$(id + ' .activate').itoggle({
			checkedLabel: 'On',
			uncheckedLabel: 'Off'
		});
	}
	
	init();
	
	function checkEsmEnabledRedirection() {
		window.location.href = '/ws/' + policyWorkspaceId + '/admin/sla_policies#' + moduleMap[selectedModule].urlHash;
	}
	
	function readFilterComponentConditions() {
		var matchType = jQuery('#condition_choicelist :checked').val(),
			conditionsData = {},
			conditionData = jQuery('#sla-filter-component').conditionFilter({
				'get_data': true,
				'fieldsJSON': conditionDataSource,
				 meta_data: lookupFields
			});

		for (var i = 0; i < conditionData.length; i++) {
			parentName = conditionData[i]['parent_name'];
			delete conditionData[i]['parent_name'];
			conditionData[i]['evaluate_on'] = parentName;
		}
		conditionsData[matchType] = conditionData;
		return conditionsData;
	};
	
	function errorHandler(err) {
		err_msg = JSON.parse(err.responseText)
		err_msg = (err_msg.errors && err_msg.errors[0]) || err_msg;
		if (err_msg.code === 'duplicate_value') {
			toastr.error(I18n.t('js_translations.wf_create_sidebar.name_taken'))
		} else if (err_msg.message){
			toastr.error(err_msg.message)
		} else {
			toastr.error(I18n.t('js_translations.common.something_went_wrong'))
		}
	}
	
	
	function validateAndReconstruct(form, type, url) {
		var conditions = form.conditions, slaPolicyForm ={};
		form.is_default = form.is_default === "true" ? true : false
		if (!form.is_default) {
			if (jQuery('.filter-list').children().length == 0) {
				jQuery('#sla-condition-error').fsBanner({
					content: I18n.t('js_translations.business_calendar.no_cond_warning'),
					canClose: false,
					type: 'error',
					multiple: false
				});
				jQuery('#sla-filter-component-btn').focus();
				return false;
			}
			if (!jQuery('#sla-filter-component').conditionFilter('validate')) {
				return false;
			}
		}
		
		if(jQuery('.sla-targets-error:visible').length) {
			return false
		}
		
		removeLevel();
		reconstructEscalations(form);
		slaPolicyForm = {
			name: form.name,
			sla_details_attributes: form.sla_details_attributes,
			escalations : form.escalations,
			description: form.description
		}
		if ((conditions.all && conditions.all.length) || (conditions.any && conditions.any.length)) {
			slaPolicyForm.conditions = conditions;
		}
		if (!Object.keys(form.escalations.resolution || {}).length) delete slaPolicyForm.escalations;
		
		privateApiAjax({
			type: type,
			url: url,
			data: ItilUtil.jsonStringifyWrapper(slaPolicyForm),
			success: function () {
				toastr.success(I18n.t(type === 'PUT' ? 'js_translations.sla_policy.sla_updated' : 'js_translations.sla_policy.sla_created'))
				checkEsmEnabledRedirection();
			},
			error: errorHandler
		});
	}

	function reconstructEscalations(formObject) {
		var visibleLevels = $('[rel=reconstruct]:visible'),
			newLevelObj = {},
			agentOptions = {};

		if (visibleLevels.length) {
			var agentType;
			visibleLevels.each(function () {
				agentOptions = {};
				$(this).find('input.attendees-email, select').each(function () {
					if ($(this).data('name') === 'email_to') {
						var attendees = $(this).select2('data');
						Object.assign(agentOptions, {
							'agents_id': [],
							'ag_list': []
						});
						for (var agList = 0; agList < attendees.length; agList++) {
							agentType = attendees[agList].type === "ag_list" ? attendees[agList].type : "agents_id";
							agentOptions[agentType].push(attendees[agList].id);
						}
					} else {
						agentOptions.time = Number($(this).select2('data').id);
					}
				});
				newLevelObj[$(this).data('level')] = agentOptions;
			});
		}
		formObject.escalations = {};
		formObject.escalations.resolution = newLevelObj;
	}
	
	$(document).ready(function () {
		jQuery(document).on('click', '#sla-filter-component_btn', function(){
			jQuery("#sla-condition-error  .fs-banner").remove();
		});

		jQuery(document).on('click', '.cancel-policy', function() {
			checkEsmEnabledRedirection();
		});
				
		jQuery(document).on('change', '.complete_within , .complete_within_unit', function(e) {
			var parentEle = jQuery(e.target).closest('td');
			var completeWithinTimeEle = jQuery(parentEle).children('.complete_within');
			var completeWithinUnitEle = jQuery(parentEle).children('select.complete_within_unit');
			
			var completeWithinTime = completeWithinTimeEle.val();
			var completeWithinUnit = completeWithinUnitEle.val();
			
			if (completeWithinTime > resolveOptions[completeWithinUnit] || ( completeWithinUnit == '60' && completeWithinTime < 15 || !completeWithinTime)) {
				completeWithinTimeEle.addClass('time-valid-error')
			} else {	
				completeWithinTimeEle.removeClass('time-valid-error');
			}
			
			if(jQuery(".complete_within.time-valid-error:visible").length) {
				$('.sla-targets-error').removeClass('hide');
			} else {
				$('.sla-targets-error').addClass('hide');
			}
		})

		jQuery(document).on('click', '#sla-policy-submit', function (event) {
			event.preventDefault();
			if ($('.sla-policy-form').valid()) {
				var formObject = jQuery('#new-helpdesk-sla-policy').serializeObject();
				var type = 'POST';
				var url = API_V2_PATH + 
					ESM_UTILS.url_generator(
						policyWorkspaceId,
						moduleMap[selectedModule].apiPath
					);
				formObject.conditions = readFilterComponentConditions();
				formObject.name = $('#sla-policy-name').val();
				formObject.sla_details_attributes = [];
				formObject.sla_targets.each(function (target, index) {
					var newObj = {};
					newObj.resolution_time = target.complete_within * target.resolution_time_unit;
					newObj.resolution_time_unit = inverseTimeUnits[target.resolution_time_unit];
					newObj.escalation_enabled = target.escalation_enabled === 'on';
					newObj.override_bhrs = target.override_bhrs === 'false' ? false : true;
					newObj.name = "SLA for " + priorityMap[index + 1].name + " priority";
					newObj.priority = index + 1;
					newObj.id = editSla && jQuery("#sla-target-priority_" + newObj.priority ).data("row-id") || undefined;
					formObject.sla_details_attributes.push(newObj);
				})
				if (editSla) {
					type = 'PUT';
					url = url + '/' + formObject.id;
				}
				validateAndReconstruct(formObject, type, url);
			}
		})
	})
	
})(jQuery)