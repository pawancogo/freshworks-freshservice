(function ($) {
	var url = window.location.href,
		queryParams = new URLSearchParams(window.location.search),
		editOla = url.indexOf('/edit') > -1,
		cloneOla = url.indexOf('?clone_id=') > -1,
		responseData = {}, 
		emailToList = {},
		savedCond = {},
		parentEntity ='ticket', 
		tpcrCondition, emailToInput, policyWorkspaceId;

	// Register OLA filter strategy configurations
	strategyUtils.registerStrategy('ola_filter_config', {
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
		itsm: function(context) {
			return {
				searchable_fields: ['requested_parent_catalog_item', 'department_id', 'requested_parent_catalog_category', 'responder_id', 'owner_id'],
				constructOptionsWithModuleInfo: null,
				getModuleStatusAndName: null,
				generateCustomLabelForSavedConditions: null,
				isMspModule: false,
				showFullTextForSelectedPill: false,
				allowEmptyRhs: false,
				search_urls: context.search_urls
			};
		}
	});

	// Register OLA agent selection strategy configuration
	strategyUtils.registerStrategy('ola_agent_selection_config', {
		msp: {
			includeWorkspaceId: false // MSP doesn't include workspace_id in agent search
		},
		itsm: {
			includeWorkspaceId: true // ITSM includes workspace_id in agent search
		}
	});

	function init() {
		policyWorkspaceId = url.split('/ws/')[1];
		policyWorkspaceId = (policyWorkspaceId && policyWorkspaceId.split('/')[0]) || 1;

		if (editOla || cloneOla) {
			var policyId = editOla ? url.split('/').slice(-2, -1) : queryParams.get('clone_id');
			privateApiAjax({
				type: 'GET',
				url: API_V2_PATH + '/ola-policies/' + policyId,
				success: function (receivedData) {
					responseData = receivedData.ola_policy;
					responseData.is_default = cloneOla ? false : responseData.is_default;
					editOlaPolicy();
					setSavedCondition(responseData.applicable_to);
					fetchMetaData(policyId);
				},
				error: function (err) {
					if(err.status ===  404) {
						window.location.href = '/404.html'
					} else {
						toastr.error(I18n.t('js_translations.common.something_went_wrong'))
					}
				}
			});
		} else {
			createOlaPolicy();
			setSavedCondition({ "all": [] });
			fetchAndRenderOlaFilterComponent({});
		}
	}
	init();

	function editOlaPolicy() {
		var olaTargets = responseData.ola_targets[0],
			entity = 'js_translations.workflow_apps.' + responseData.parent_entity,
			allEscalations, filteredChoice = [], escalations, defaultEscOptionIds = [0, -1, -2, -3], escalation_time;

		escalations = responseData.escalation.resolution || [],
			allEscalations = escalations.slice();
		for (var escalation = 1; escalation <= escalations.length; escalation++) {
			if(escalations[escalation-1]) {
				escalation_time = escalations[escalation - 1].escalation_time;
				time[escalation] = escalations[escalation-1].escalation_when == 'before' ? escalation_time * -1: escalation_time;
			}
		}
		while (escalations.length < 3) {
			escalations.push({
				class: 'hide'
			})
		}
		if (cloneOla) responseData.name = I18n.t('js_translations.business_rules.copy_of') + " "+ responseData.name;
		responseData.escalation.resolution = escalations;
		parentEntity = responseData.parent_entity;
		responseData.entity = I18n.t(entity);
		olaTargets.resolution_time_unit = OLA_CONSTANTS.timeUnits[olaTargets.resolution_time_unit];
		olaTargets.resolve_within = Math.floor(olaTargets.resolve_within / olaTargets.resolution_time_unit) || 15;
		bindCreateEditPolicy(cloneOla ? 'new' : 'edit');
		for (var index = 1; index < 4; index++) {
			emailToInput = jQuery("input.select-dropdown.attendees-email#email-to" + index);
			emailToList = escalations[index - 1];
			if (!emailToList.class) {
				emailToList.agents.each(function (agent) {
					agent.type = 'agent';
				})
				emailToList.groups.each(function (group) {
					group.type = 'ag_list'
				})
				emailToList = [].concat(emailToList.agents, emailToList.groups)

				filteredChoice = OLA_CONSTANTS.defaultEmailToChoices.concat(emailToList.filter(function (option) {
					return defaultEscOptionIds.indexOf(option.id) == -1;
				}))
			} else {
				filteredChoice = OLA_CONSTANTS.defaultEmailToChoices.slice();
			}
			selectAgentOptions(emailToInput, filteredChoice, emailToList || []);
		}

		if (allEscalations.length < 3) {
			$('.ola-policies').find('.add-next-level .level').html(allEscalations.length + 1);
		} else {
			$('.add-next-level').hide();
		}
	}

	function createOlaPolicy() {
		var name;

		name = queryParams.get('name');
		parentEntity = queryParams.get('parent_entity') || parentEntity;
		responseData = {
			name: name && decodeURI(name),
			parent_entity: parentEntity,
			entity: I18n.t('js_translations.workflow_apps.' + parentEntity),
			ola_targets: [{
				business_hours: true,
				escalation_enabled: true,
				resolve_within: 15,
				resolution_time_unit: 1

			}],
			escalation: {
				resolution: [{ class: 'hide' }, { class: 'hide' }, { class: 'hide' }]
			}
		}
		bindCreateEditPolicy('new');
		for (var index = 1; index < 4; index++) {
			emailToInput = jQuery("input.select-dropdown.attendees-email#email-to" + index);
			emailToList = [];
			selectAgentOptions(emailToInput, OLA_CONSTANTS.defaultEmailToChoices, emailToList);
		}
		$('.ola-policies').find('.add-next-level .level').text(1);
	}

	function bindCreateEditPolicy(action) {
		OLA_CONSTANTS.defaultEmailToChoices.each(function(choice) {
			if(choice.id === -2 || choice.id === -3) {
				choice.name = I18n.t(choice.name, { entity: responseData.entity });
			}
		});
		$('.create-ola').html(
			HBSUtils.getTemplate('ola_policies/create-edit')({
				data_module: "tasks",
				action: action,
				actionVal: OLA_CONSTANTS.action[action],
				data: responseData,
				resolution_unit: OLA_CONSTANTS.resolutionUnit,
				business_hours: OLA_CONSTANTS.businessHours,
				escalation_unit: OLA_CONSTANTS.escalationUnit
			})
		)
		//need cleanup in sla to remove this labscript
		$LAB.script(LAB_URL_LIST.sla_policy);
		$('.add-desc').on('click', function () {
			$(this).hide();
			$('.desc-content').show()
		})
		if(restrictedWorkspace && responseData.workspace_id == globalWorkspaceId) {
			ESM_UTILS.disableFormElements('.ola-policy-form .ui-form', '.create-ola #ola-policy-submit', '.create-ola .cancel-policy, .ola-policy-form .escalation, .ola-policy-form .ola-conditions, .ola-policy-form #ola-filter-component');
		}
	}

	function fetchAndRenderOlaFilterComponent(metaData) {
		if (Object.keys(savedCond)[0] === 'all') {
			jQuery("#all-radio").attr('checked', 'checked');
		} else {
			jQuery("#any-radio").attr('checked', 'checked');
		}
		privateApiAjax({
			type: 'GET',
			url: API_V2_PATH + '/ola-policies/fields',
			data: {
				modules: [parentEntity]
			},
			success: function (receivedData) {
				renderOlaFilterComponent(receivedData, savedCond[Object.keys(savedCond)[0]], metaData);
			}
		});
	};

	function fetchMetaData(policyId) {
		privateApiAjax({
			type: 'GET',
			url: API_V2_PATH + '/ola-policies/meta-data?id=' + policyId,
			success: function (data) {
				fetchAndRenderOlaFilterComponent(data.meta || {});
			}
		});
	}

	function setSavedCondition(cond) {
		var evaluateOn, tempCond;

		if (cond.all || cond.any) {
			tempCond = cond[Object.keys(cond)[0]];
			for (var i = 0; i < tempCond.length; i++) {
				evaluateOn = tempCond[i]['evaluate_on'];
				delete tempCond[i]['evaluate_on'];
				tempCond[i]['parent_name'] = evaluateOn;
			}
		}
		savedCond = cond;
	};

	function selectAgentOptions(select_element, defaultEmailToChoices, emailToList) {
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
		
		// Use strategy configuration for OLA agent selection
		strategyUtils.requireStrategy('ola_agent_selection_config', function(agentConfig) {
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
								'id': item.id.toString(),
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
					if (emailToList != null) {
						if (emailToList.class) {
							emailToList = [];
						} else {
							emailToList.each(function (option) {
								if (option.id === 0) {
									option.id = option.id.toString();
								}
							})
						}
						callback(emailToList);
					}
				},
				formatResult: reqOptions,
				formatSelection: reqOptions
			}).select2('val', []);
		});
	}

	function readFilterComponentConditions() {
		var matchType = jQuery('#condition_choicelist :checked').val(),
			conditionsData = {},
			conditionData = jQuery('#ola-filter-component').conditionFilter({
				'get_data': true,
				'fieldsJSON': tpcrCondition,
				'get_field_type': true
			}), parentName;

		for (var i = 0; i < conditionData.length; i++) {
			parentName = conditionData[i]['parent_name'];
			delete conditionData[i]['parent_name'];
			conditionData[i]['evaluate_on'] = parentName;
		}
		conditionsData[matchType] = conditionData;
		return conditionsData;
	};

	function renderOlaFilterComponent(permittedConditions, savedCond, metaData) {
		var currentWorkspaceId = responseData.workspace_id || policyWorkspaceId;
		var lookupConditions = _.find(permittedConditions, function (cond) { return (cond.name == 'ticket' || cond.name == 'change')}),
			conditionFilter, lookupFields;

		lookupFields = lookupConditions && lookupConditions.lookup_fields ? lookupConditions.lookup_fields : {};
		metaData.lookupFields = lookupFields;
		metaData.current_workspace_id = currentWorkspaceId;
		tpcrCondition = permittedConditions;
		
		// Use strategy configuration for OLA filter component
		var filterContext = {
			current_workspace_id: currentWorkspaceId,
			search_urls: OLA_CONSTANTS.conditionFilter.search_urls
		};
		
		strategyUtils.requireStrategy('ola_filter_config', function(filterConfig) {
			var allSearchableFields = filterConfig.searchable_fields.concat(Object.keys(lookupFields));
			
			conditionFilter = OLA_CONSTANTS.conditionFilter;
			conditionFilter.fieldsJSON = tpcrCondition;
			conditionFilter.set_data = savedCond;
			conditionFilter.searchable_fields = allSearchableFields;
			conditionFilter.search_urls = filterConfig.search_urls;
			conditionFilter.constructOptionsWithModuleInfo = filterConfig.constructOptionsWithModuleInfo;
			conditionFilter.getModuleStatusAndName = filterConfig.getModuleStatusAndName;
			conditionFilter.generateCustomLabelForSavedConditions = filterConfig.generateCustomLabelForSavedConditions;
			conditionFilter.globalWorkspaceId = globalWorkspaceId;
			conditionFilter.isMspModule = filterConfig.isMspModule;
			conditionFilter.showFullTextForSelectedPill = filterConfig.showFullTextForSelectedPill;
			conditionFilter.removeIdsSuffix = true;
			conditionFilter.allowEmptyRhs = filterConfig.allowEmptyRhs;
			conditionFilter.meta_data = metaData;
			jQuery('#ola-filter-component').conditionFilter(conditionFilter);
		}, filterContext);
	};

	function validateAndReconstruct(form, type, url) {
		var applicableTo = form.applicable_to, olaPolicyForm ={};
		form.is_default = form.is_default === "true" ? true : false
		if (!form.is_default) {
			if (jQuery('.filter-list').children().length == 0) {
				jQuery('#ola-condition-error').fsBanner({
					content: I18n.t('js_translations.business_calendar.no_cond_warning'),
					canClose: false,
					type: 'error',
					multiple: false
				});
				jQuery('#ola-filter-component-btn').focus();
				return false;
			}
			if (!jQuery('#ola-filter-component').conditionFilter('validate')) {
				return false;
			}
		}
		removeLevel();
		reconstructEscalations(form);
		olaPolicyForm = {
			name: form.name,
			ola_targets: form.ola_targets,
			escalation : form.escalation,
			description: form.description
		}
		if ((applicableTo.all && applicableTo.all.length) || (applicableTo.any && applicableTo.any.length)) {
			olaPolicyForm.applicable_to = applicableTo;
		}
		if (!form.escalation.resolution.length) olaPolicyForm.escalation = null;
		if(!editOla) olaPolicyForm.parent_entity = form.parent_entity;
		olaPolicyForm.workspace_id = responseData.workspace_id;
		privateApiAjax({
			type: type,
			url: url,
			data: ItilUtil.jsonStringifyWrapper(olaPolicyForm),
			success: function () {
				toastr.success(I18n.t(type === 'PUT' ? 'js_translations.ola_policy.update' : 'js_translations.ola_policy.success'))
				checkEsmEnabledRedirection();
			},
			error: function (err) {

				err_msg = JSON.parse(err.responseText)
				err_msg = (err_msg.errors && err_msg.errors[0]) || err_msg;
				if (err_msg.message.indexOf('reached the limit') > -1) {
					var entity = I18n.t('js_translations.workflow_apps.' + parentEntity);
					toastr.error(I18n.t('js_translations.ola_policy.maximum_value', { entity : entity }))
				} else if (err_msg.code === 'duplicate_value') {
					toastr.error(I18n.t('js_translations.wf_create_sidebar.name_taken'))
				} else if (err_msg.message){
					toastr.error(err_msg.message)
				} else {
					toastr.error(I18n.t('js_translations.common.something_went_wrong'))
				}
			}
		});
	}

	function reconstructEscalations(formObject) {
		var visibleLevels = $('[rel=reconstruct]:visible'),
			newLevelArr = [],
			agentOptions = {};

		if (visibleLevels.length) {
			var agentType;
			visibleLevels.each(function () {
				agentOptions = {};
				agentOptions.level = $(this).data('level')
				$(this).find('input.attendees-email, select').each(function () {
					if ($(this).data('name') === 'email_to') {
						var attendees = $(this).select2('data');
						Object.assign(agentOptions, {
							'agents_id': [],
							'ag_list': []
						});
						for (var agList = 0; agList < attendees.length; agList++) {
							agentType = attendees[agList].type === "ag_list" ? attendees[agList].type : "agents_id";
							agentOptions[agentType].push(Number(attendees[agList].id));
						}
					} else {
						agentOptions.escalation_time = Number($(this).select2('data').id);
					}
				});
				newLevelArr.push(agentOptions)
			});
		}
		formObject.escalation = {};
		formObject.escalation.resolution = newLevelArr;
	}

	function checkEsmEnabledRedirection() {
		window.location.href = '/ws/' + policyWorkspaceId + '/admin/sla_policies#tasks';
	}

	$(document).ready(function () {
		jQuery(document).on('change', '#response-time, #resolve-within', function () {
			var resolveTime = $('#resolve-within').val(),
				responseTime = $('#response-time').val();

			if (responseTime > OLA_CONSTANTS.resolveOptions[resolveTime] || ( resolveTime == '60' && responseTime < 15 || !responseTime)) {
				$('.ola-targets-error').removeClass('hide')
			} else {
				$('.ola-targets-error').addClass('hide')
			}
		});

		jQuery(document).on('click', '#ola-filter-component_btn', function(){
			jQuery("#ola-condition-error  .fs-banner").remove();
		});

		jQuery(document).on('click', '.cancel-policy', function() {
			checkEsmEnabledRedirection();
		});

		jQuery(document).on('click', '#ola-filter-component-btn', function () {
			jQuery("#ola-condition-error  .fs-banner").remove();
		});

		jQuery(document).on('click', '#ola-policy-submit', function (event) {
			event.preventDefault();
			if ($('.ola-policy-form').valid() && $('.ola-targets-error').hasClass('hide')) {
				var formObject = jQuery('#new-helpdesk-ola-policy').serializeObject(),
					type = 'POST',
					url = API_V2_PATH + '/ola-policies';

				formObject.applicable_to = readFilterComponentConditions();
				parentEntity = formObject.parent_entity = formObject.parent_entity || 'ticket';
				formObject.name = $('#ola-policy-name').val();
				formObject.ola_targets = [formObject.ola_targets].each(function (target) {
					target.resolve_within = target.resolve_within * target.resolution_time_unit;
					target.resolution_time_unit = OLA_CONSTANTS.inverseTimeUnits[target.resolution_time_unit];
					target.escalation_enabled = true;
					target.business_hours = target.business_hours === 'false' ? false : true;
				})
				if (editOla) {
					type = 'PUT';
					url = url + '/' + formObject.id;
				}
				validateAndReconstruct(formObject, type, url);
			}
		})
	})

})(jQuery);