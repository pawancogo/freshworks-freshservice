var userFilters = (function ($) {
	var methods = {};
	var groups_name_map = {};
	var workspace_admin_roles = [];
	var scope_restricted_role_ids = [];
	var global_ws_roles = [];
	var endash = '&#8211;';
	var GROUP_SCOPE_ID = 2;

	methods.attachEvents = function (groups) {
		groups.forEach(function (item) {
			groups_name_map[item.group.id] = item.group.name;
		});
		var edit_account_roles_btn;
		// When edit account roles modal opens
		$(document).on('show.bs.modal', '#edit_account_roles', function () {
			edit_account_roles_btn = $('#edit_account_roles-submit');
			edit_account_roles_btn.addClass('disabled');
			var edit_list = $('#edit_account_roles .roles-list');
			selected_roles = [],
				unselected_roles = [];
			edit_list.empty();

			// assigned_roles gets updated when roles are fetched
			$.each(assigned_roles, function (i, item) {
				selected_roles.push(item.role_id);
				edit_list.append(userFilters.roleItem(item.role_id, item.role_name));
			});
			userFilters.initRolesDropdown();
			setTimeout(function () {
				$('#edit_account_roles #select-roles').select2('open');
			}, 500);
		});

		jQuery(document).on('click', '.show-elevated-roles', function(){
			workspaceFilters.show_elevated_permission_ws = ($(this).data().workspace_id);
			jQuery('#agent-roles-elevated-trigger').trigger('click');
		  });

		  jQuery(document).on('show.bs.modal', '#roles-elevated-permissions', function(){
			workspaceFilters.populatePermissionsModal();
		});

		// Account Roles selection in dropdown
		$(document).on('change', '#select-roles', function () {
			var role = $(this).select2('data');
			selected_roles.push(role.id);
			if(selected_roles.length) {
				edit_account_roles_btn.removeClass('disabled');
			}
			$('#edit_account_roles .roles-list').append(userFilters.roleItem(role.id, role.name));
			userFilters.initRolesDropdown();
			$("#select-roles").val(null).trigger("change");
		});

		// Remove Account role
		$(document).on('click', '#edit_account_roles .remove-role', function () {
			//Added this condition to check whether there is no change between assined roles and selected roles
			//Also this event will be triggered before the role is removed so we need to check for length 1.
			if ((assigned_roles.length === 0) && (selected_roles.length === 1)) {
				edit_account_roles_btn.addClass('disabled');
			} else {
				edit_account_roles_btn.removeClass('disabled');
			}
			var role_id = $(this).data('id');
			selected_roles.splice(selected_roles.indexOf(+role_id), 1);
			$(this).closest('li').remove();
			userFilters.initRolesDropdown();
		});

		// Show Account Roles dropdown
		$(document).on('click', '#edit_account_roles #add-roles', function () {
			$('#select-roles').select2('open');
		});

		// Submit all selected account wide roles
		$(document).on('click', '#edit_account_roles-submit', function () {
			userFilters.updateAccountWideRoles(global_workspace_id);
		});

		$(document).on('click', '#view-more-roles, #roles-edit-btn', function () {
			$('#edit-roles-trigger').trigger('click');
			workspaceFilters.renderWSModalFooter();
		});

		// Hide detach groups layer
		$(document).on('click', '#detach-group-layer-cancel, #detach-agent-group-confirm-modal-submit', function () {
			$('#detach-group-layer').hide();
		});

		// Edit Workspace and respective Groups Roles
		$(document).on('click', '.edit-workspace', function (e) {
			if ($(this).hasClass('disabled')) {
				e.preventDefault();
				e.stopPropagation();
				return;
			}

			e.stopPropagation();
			var workspaceData =  $(this).data(),
				workspace_id = workspaceData.workspace_id,
				modal_title = workspaceData.modal_title;
				agentSoleManager = workspaceData.agent_sole_manager;
			var modalType = hide_workspace_info ? 'groups_only' : 'workspace_groups_roles';

			methods.openWorkspaceGroupsModal({
				workspace_id: workspace_id,
				modal_title: modal_title,
				type: modalType,
				agentSoleManager: agentSoleManager
			});

			$('#workspace_roles').data('workspace_id', workspace_id).find('.modal-header h3').text(modal_title).attr('title', modal_title);
			$('#agent-condition-criteria').empty();
			workspaceFilters.current_ws_id = workspace_id;
			workspaceFilters.is_ws_addition = false;
			workspaceFilters.renderWSModalHeader();
			workspaceFilters.renderWSModalFooter();
			$('#group-member-component').removeClass('groups-role-disabled');
			$('#agent-condition-criteria').removeClass('disabled')
			$("#group-member-component :input").prop("disabled", false);
			if(show_ws_sections){
				$('.roles-header-container .help-text').text(I18n.t("js_translations.workspace.agents.esm_roles_helptext", {user_name: agent_name, workspace_name: workspaceData.workspace_name}));
				$('.groups-header-container .help-text').text(I18n.t("js_translations.workspace.agents.esm_member_helptext", {user_name: agent_name, workspace_name: workspaceData.workspace_name}));
			}
			else{
				$('.roles-header-container .help-text').text(I18n.t("js_translations.workspace.agents.esm_roles_helptext_single_ws", {user_name: agent_name}));
				$('.groups-header-container .help-text').text(I18n.t("js_translations.workspace.agents.esm_member_helptext_single_ws", {user_name: agent_name}));
			}
			jQuery("#workspace_groups").removeAttr('tabindex');
		});

	$(document).on('click', '.show-more-text', function () {
		var workspace_id = $(this).data().workspace_id;
		if (show_ws_sections) {
			$(this).closest('#workspace-' + workspace_id).find('.edit-workspace').trigger('click');
		}
		else {
			var $card = $(this).closest('.client-access-card');
			if ($card.length && workspace_id) {
				var modalType = hide_workspace_info ? 'groups_only' : 'workspace_groups_roles';
				methods.openWorkspaceGroupsModal({
					workspace_id: workspace_id,
					type: modalType
				});
			} else {
				$(document).find('.groups-wrapper .edit-workspace').trigger('click');
			}
		}
	});
		all_roles.forEach(function (role) {
			if (role.role_type == 1) {
				workspace_admin_roles.push(role.id);
			}
			if (role.role_type == 1 || role.name === 'Executive Insights') {
				scope_restricted_role_ids.push(role.id);
			}
		});
	}

	// In MSP client ACL view, clicking "Add groups" opens the workspace groups modal in groups-only mode
	$(document).on('click', '#client-groups-roles-container .client-access-card--groups .add-text', function (e) {
		e.preventDefault();

		if (typeof has_agent_edit_access !== 'undefined' && !has_agent_edit_access) { return; }
		if (typeof global_workspace_id === 'undefined') { return; }

		var workspace_id = $(this).data('workspace_id') || global_workspace_id;

		if (typeof methods.openWorkspaceGroupsModal === 'function') {
			methods.openWorkspaceGroupsModal({
				workspace_id: workspace_id,
				type: 'groups_only'
			});
		}
	});

	methods.openWorkspaceGroupsModal = function (options) {
		var workspace_id = options.workspace_id;
		var modal_title = options.modal_title || I18n.t('js_translations.groups');
		var type = options.type || 'workspace_groups_roles';
		var agentSoleManager = options.agentSoleManager;

		// Enable and show groups section within modal
		$('#group-member-component').removeClass('hide groups-role-disabled');
		$('#group-member-component :input').prop('disabled', false);

		if (type === 'groups_only') {
			$('#agent-condition-criteria').addClass('hide');
			$('.roles-header-container').addClass('hide');
		} else {
			$('#agent-condition-criteria').removeClass('hide');
			$('.roles-header-container').removeClass('hide');
		}

	var $workspaceGroups = $('#workspace_groups');
	$workspaceGroups
		.data('workspace_id', workspace_id)
		.find('.modal-header h3')
		.text(modal_title)
		.attr('title', modal_title);

	setTimeout(function () {
		if (window.userFilters && typeof userFilters.fetchRolesAndGroups === 'function') {
			userFilters.fetchRolesAndGroups(
				workspace_id,
				type,
				false,
				options.extraOptions || { agentSoleManager: agentSoleManager }
			);
		}
		methods.attachHeaderScrollShadow();
	}, 300);

	$('#workspace-group-trigger').trigger('click');
	$workspaceGroups.removeAttr('tabindex');
	}

	methods.initRolesDropdown = function () {
		unselected_roles = _.filter(all_roles, function (obj) { return (!selected_roles.includes(obj.id) && obj.role_type === 1); });
		$('#select-roles').select2({
			data: { results: unselected_roles, text: function (item) { return item.name; } },
			formatResult: function (item) { return item.name; },
			formatSelection: function (item) { return item.name; }
		});
	}

	methods.roleItem = function (id, name) {
		if(can_edit_account_wide_roles){
			return '<li class="mb10"><span class="ficon-minus-o remove-role cursor-pointer mr10" data-id="' + id + '"></span><div class="entity-item w100">' + DOMPurify.sanitize(name) + '</div></li>';
		}
		else{
			if(is_same_agent){
				return '<li class="mb10 disabled tooltip" data-original-title="'+I18n.t('js_translations.filter_component.agent_operators.edit_role_permission')+'"><span class="ficon-minus-o remove-role cursor-pointer mr10" data-id="' + id + '"></span><div class="entity-item w100">' + DOMPurify.sanitize(name) + '</div></li>';
			}
			else{
				return '<li class="mb10 disabled" data-placement = "above" data-original-title="'+I18n.t('js_translations.filter_component.agent_operators.edit_role_permission')+'"><span class="ficon-minus-o remove-role cursor-pointer mr10" data-id="' + id + '"></span><div class="entity-item w100">' + DOMPurify.sanitize(name) + '</div></li>';
			}
		}
	}

	methods.fetchRolesAndGroups = function (workspace_id, type, update_dom, options) {
		var ws_id = primary_workspace_id ? primary_workspace_id : workspace_id;
		ws_id = agent_permissions_global ? global_workspace_id : ws_id;
		privateApiAjax({
			url: API_V2_PATH + "/ws/" + ws_id + "/groups/workspace_groups?business_agent="+is_business_agent,
			type: 'GET',
			success: function (res) {
				allGroupsData = res.groups;
				allGroupsData.forEach(function (group) {
					group.value = group.name;
					group.id = group.id.toString();
					group.text = group.name;
					group.approval_required = group.approval_required;
					group.isSoleLeader = group.leader;
				})
				methods.createGroupsAndRolesDOM(workspace_id, type, agent_permissions_global ? update_dom : false, options);

				if(!agent_permissions_global && primary_workspace_id){
					methods.createGroupsAndRolesDOM(primary_workspace_id, type, update_dom, options);
				}
			},
			error: function (res) {
				toastr.error(I18n.t("js_translations.common.something_went_wrong"));
			}
		});
	}

	methods.createGroupsAndRolesDOM = function (workspace_id, type, update_dom, options) {
		var agentSoleManager = options && options.agentSoleManager;
		var requestData = {};
		
		if (!hide_workspace_info) {
			requestData.workspace_id = workspace_id;
		}
		
		privateApiAjax({
			url: API_V2_PATH + "/agents/" + agent_id + "/get_user_roles_with_scope_of_workspace",
			data: requestData,
			async: false,
			success: function (res) {
				userFilters.roles_and_groups_response = res;
				if(!secret_groups_enabled){
					res.pending_member_groups = [];
					res.pending_observer_groups = [];
					res.pending_leader_groups = [];
				}
				if(!(agent_permissions_global || show_ws_sections)){
					res.roles_and_scope = res.roles_and_scope.concat(global_ws_roles);
				}
				global_ws_roles = [];
				if (!show_ws_sections && update_dom) {
					if(!agent_permissions_global && workspace_id == global_workspace_id){
						global_ws_roles = res.roles_and_scope;
					}
					else{
						workspaceFilters.generateHTMLRolesGroups(res, global_workspace_id, groups_name_map);
					}
				}
				if(workspace_id == global_workspace_id){
					global_ws_roles = res.roles_and_scope;
				}

				roles_tab_opened = true;
				if (type === 'workspace_groups_roles' || type === 'groups_only') {
					if (hide_workspace_info) {
						var leaderGroupIds = []
							.concat(res.member_of || [], res.observer_of || [])
							.filter(function (g) { return g && g.leader; })
							.map(function (g) { return Number(g.group_id); })
							.concat((res.pending_leader_groups || []).map(function (id) { return Number(id); }))
							.filter(function (id) { return typeof id === 'number' && !isNaN(id); });

						rolesFilterOpts.select2RowOpts.leaderGroups = Array.from(new Set(leaderGroupIds));
					}

					rolesFilterOpts.existingRoles = res.roles_and_scope.map(function (obj) {

						if (obj.group_id.length) {
							var groups_array = [];
							obj.group_id.forEach(function (item) {
								groups_array.push(item.toString());
							});
							return ({
								'name': obj.role_id,
								'operator': obj.scope,
								'value': groups_array
							})
						}
						return ({
							'name': obj.role_id,
							'operator': obj.scope,
							'value': []
						});
					});
					userFilters.resetGroupsFilter();
					// REMOVE GROUPs WITH PENDING LEADER APPROVALS
					// THEY WILL BE PRINTED FROM PENDING APPROVAL GROUP JSON
					res.member_of = _.filter(res.member_of, function(obj){
						return !res.pending_leader_groups.includes(parseInt(obj.group_id));
					});
					res.observer_of = _.filter(res.observer_of, function(obj){
						return !res.pending_leader_groups.includes(parseInt(obj.group_id));
					});
		
					var selected_members = _.clone(res.pending_member_groups),
						selected_observers = _.clone(res.pending_observer_groups),
						all_selected_ids = [];
					$.each(res.member_of, function (i, obj) {
						selected_members.push({
							id: obj.group_id + '',
							text: groups_name_map[obj.group_id],
							restricted: obj.restricted_group,
							isSoleLeader: methods.isSoleLeader(res.sole_leader_in_groups, obj.group_id),
							isPendingApproval: true,
						});
						all_selected_ids.push(obj.group_id+'');
					});
					// GET ALL THE PENDING APPROVAL GROUPS
					var pending_approval_groups = [];
					res.pending_member_groups.forEach(function(obj){
						all_selected_ids.push(obj.id+'');
						pending_approval_groups.push(obj.id);
					})

					res.pending_observer_groups.forEach(function(obj){
						all_selected_ids.push(obj.id+'');
						pending_approval_groups.push(obj.id);
					});
						pending_approval_groups = _.filter(pending_approval_groups, function(obj){
						return !res.pending_leader_groups.includes(parseInt(obj));
					});
					
					$.each(res.observer_of, function (i, obj) {
						selected_observers.push({
							id: obj.group_id + '',
							text: groups_name_map[obj.group_id],
							restricted: obj.restricted_group,
							isSoleLeader: methods.isSoleLeader(res.sole_leader_in_groups, obj.group_id),
							isPendingApproval: true,
						});
						all_selected_ids.push(obj.group_id+'');
					});

					var non_selected_groups = _.filter(allGroupsData, function (obj) {
						return !all_selected_ids.includes(obj.id);
					});

					rolesFilterOpts.select2RowOpts.selected_member_options = selected_members;
					rolesFilterOpts.select2RowOpts.selected_observer_options = selected_observers;
					rolesFilterOpts.select2RowOpts.all_non_selected_options = non_selected_groups;
					rolesFilterOpts.select2RowOpts.all_selected_options = selected_members.concat(selected_observers);
					rolesFilterOpts.excludeAdminRoles = res.excluded_roles || [];
					rolesFilterOpts.groups = selected_members.concat(selected_observers)
					rolesFilterOpts.groups.forEach(function (item) {
						item.name = item.text;
					});
					rolesFilterOpts.adminIds = scope_restricted_role_ids;
					rolesFilterOpts.agentSoleManager = agentSoleManager;
					rolesFilterOpts.type = type;

					// REMOVE GROUPS THAT ARE AWAITING APPROVALS
					var removed_pending_groups = _.filter(rolesFilterOpts.groups, function (obj) {
						return !pending_approval_groups.includes(obj.id);
					});
					rolesFilterOpts.groups = removed_pending_groups;
					if (type === 'workspace_groups_roles') {
						userFilters.rolesFilterInit(rolesObj, rolesFilterOpts);
					}
					userFilters.groupsFilterInit(rolesObj, rolesFilterOpts);
				}
				else {
					userFilters.updateAccountRolesDom(res && res.roles_and_scope);
				}
			},
			error: function (res) {
				if(res && res.responseText && (typeof res.responseText == 'string')) {
					var responseMessage = JSON.parse(res.responseText);
					toastr.error((responseMessage && responseMessage.message) || I18n.t("js_translations.common.something_went_wrong"));
				} else {
					toastr.error(I18n.t("js_translations.common.something_went_wrong"));
				}
			}
		});
	}

	methods.isSoleLeader = function (sole_leader_in_groups, group_id) {
		return sole_leader_in_groups && sole_leader_in_groups.includes(group_id);
	}

	methods.resolveWorkspaceId = function (workspace_id) {
		if (workspace_id != null) return workspace_id;
		if (typeof primary_workspace_id !== 'undefined' && primary_workspace_id != null) return primary_workspace_id;
		return null;
	};

	methods.applyWorkspaceToRoles = function (workspaceId, roles) {
    var resolvedWorkspaceId = methods.resolveWorkspaceId(workspaceId);
    var updatedRoles = roles || [];

    if (resolvedWorkspaceId != null) {
      // IMPORTANT: In MSP multi-workspace scenarios, roles may already have workspace_ids
      // pre-assigned based on their type (e.g., admin_roles → global_workspace_id, 
      // data_roles → primary_workspace_id). We must NOT override these existing assignments
      // Preserves existing multi-workspace assignments in MSP scenarios
      updatedRoles = updatedRoles.map(function (role) {
        if (!role.workspace_ids) {
          role.workspace_ids = [resolvedWorkspaceId];
        }
        return role;
      });
    }

    return { workspaceId: resolvedWorkspaceId, roles: updatedRoles };
  };

	methods.updateAccountWideRoles = function (workspace_id) {
		var roles_list = [];
		if (selected_roles.length) {
			$.each(selected_roles, function (i, id) {
				roles_list.push({ "role_id": id, "assignment_scope": "entire_helpdesk" });
			});
		}

		if (is_msp_client_acl) {
			var result = methods.applyWorkspaceToRoles(workspace_id, roles_list);
			workspace_id = result.workspaceId;
			roles_list = result.roles;
		}

		var payload = {
			"roles": roles_list,
			"workspace_id": workspace_id
		};

		privateApiAjax({
			url: API_V2_PATH + "/agents/" + agent_id + "/map_workspace_roles",
			type: 'PUT',
			data: ItilUtil.jsonStringifyWrapper(payload),
			success: function (res) {
				userFilters.updateAccountRolesDom(res);
				$('#edit_account_roles-cancel').click();
				toastr.success(I18n.t("js_translations.workspace.agents.roles_updated_success"));
			},
			error: function (res) {
				toastr.error(I18n.t("js_translations.common.something_went_wrong"));
			}
		});
	}

	methods.updateAccountRolesDom = function (roles) {
		var roles_list = $('#roles-list');
		roles_list.empty();
		if (roles && roles.length) {
			$('#no-roles-block, #roles-loading, #edit-roles-trigger').addClass('hide');
			$('#edit-account-wide-roles').removeClass('hide');
			assigned_roles = roles;
			$.each(assigned_roles, function (i, item) {
				if (i > 3) return false;
				if(can_edit_account_wide_roles){
					roles_list.append('<li class="entity-item mb10">' + item.role_name + '</li>');
				}
				else{
					if(is_same_agent){
						roles_list.append('<li class="entity-item mb10 disabled tooltip" data-original-title="'+I18n.t('js_translations.filter_component.agent_operators.edit_role_permission')+'">' + item.role_name + '</li>');
					}
					else{
						roles_list.append('<li class="entity-item mb10 disabled" data-placement = "right" data-original-title="'+I18n.t('js_translations.filter_component.agent_operators.edit_role_permission')+'">' + item.role_name + '</li>');
					}
				}
			});
			if (assigned_roles.length > 4) {
				roles_list.append('<li id="view-more-roles"><a class="entity-item mb10 btn-block" href="javascript:void(0)">+' + (assigned_roles.length - 4) + ' ' + I18n.t('js_translations.more') + '</a></li>');
			}
		}
		else if (roles && roles.length === 0) { // empty state
			$('#no-roles-block, #edit-roles-trigger').removeClass('hide');
			$('#roles-loading, #edit-account-wide-roles').addClass('hide');
			assigned_roles = [];
		}
	}

	methods.processFilterOptions = function (options, rolesOpts) {
		var choices = [];
		var options_text = {
			"0": I18n.t('js_translations.filter_component.agent_operators.all_groups'),
			"1": I18n.t('js_translations.filter_component.agent_operators.' + (rolesOpts.agent_assignability_enabled ? 'member_of_groups_observer_enabled' : 'member_of_groups')),
			"2": I18n.t('js_translations.filter_component.agent_operators.groups'),
			"3": I18n.t('js_translations.filter_component.agent_operators.items_assigned'),
		};

		var options_text_esm = {
			"0": I18n.t('js_translations.filter_component.agent_operators.all_groups_ws'),
			"1": I18n.t('js_translations.filter_component.agent_operators.' + (rolesOpts.agent_assignability_enabled ? 'member_of_groups_observer_enabled_ws' : 'member_of_groups_ws')),
			"2": I18n.t('js_translations.filter_component.agent_operators.groups'),
			"3": I18n.t('js_translations.filter_component.agent_operators.items_assigned_ws'),
		};

		this.isSameAgent = rolesOpts.select2RowOpts.isSameAgent;
		if (rolesOpts.isAdvanceAccessCont && (rolesOpts.isEditPage && rolesOpts.groups.length != 0)) {
			choices = rolesOpts.groups;
		} else {
			choicelist = _.without(AGENT_SHOW_CONSTANTS.role_scopes_available, '2');
		}

		$.each(options, function (key, val) {
			if (rolesOpts.adminIds.indexOf(parseInt(this.name)) != -1) {
				this.field_type = 'admin_role';
			}
			val.choices = choices;
		});

		var options_list = {
			'choicelist': AGENT_SHOW_CONSTANTS.role_scopes_available,
			'admin_role': ['0']
		};
		var filterOptions = {
			'fieldsJSON': options,
			'captureAutocompleteText': true,
			'unique_selection': true,
			'agentRolesFilter': true,
			'disable_default_input': 'disabled',
			'set_data': rolesOpts.existingRoles,
			'isAdvanceAccessEnabled': rolesOpts.isAdvanceAccessCont,
			'multiSelectOps_list': "['2']", // all the operators list
			'no_value_ops_list': AGENT_SHOW_CONSTANTS.no_value_ids, // Value is not required for these scope ids, required only for specified groups scope where id is 2
			'ops_list': options_list,
			'ops_text': show_ws_sections ? options_text_esm : options_text,
			'placeholders': AGENT_SHOW_CONSTANTS.roles_help_text,
			'un_selected_choices': rolesOpts.allGroups,
		};

		return {
			filterOptions: filterOptions,
			rolesOpts: rolesOpts
		}
	}

	methods.rolesFilterInit = function (options, rolesOpts) {
		
		// This callback will be called for init
		jQuery(document).on('cf.init', '#agent-condition-criteria', function(e, opts) {
			cleanFieldsJSON(opts);
			jQuery('#workspace_groups-submit').attr('disabled', false);
		});

		// This callback will be called for each role change
		jQuery(document).on('cf.change', '#agent-condition-criteria', function(e, opts) {
			if (freddyCopilotConfig.enabled && !freddyCopilotConfig.hasExistingFreddyAIRole && !freddyCopilotConfig.availableLicCount) {
				if (opts.type === 'name' && freddyCopilotConfig.freddyAIRoleIds.includes(opts.name)) {
					if (!jQuery("#agent-condition-criteria .copilot-license-warning").length) {
						jQuery('#agent-condition-criteria .filter-list').after('<p class="pl24 copilot-license-warning fsize-12"><span class="ficon-warning-circle fsize-14"></span> ' + freddyCopilotConfig.licWarningText + '</p>');
						jQuery('#workspace_groups-submit').attr('disabled', true);
					}
				}
			}
		});

		// This callback will be called for each role removal
		jQuery(document).on('cf.remove', '#agent-condition-criteria', function(e, opts) {
			cleanFieldsJSON(opts);
			if (jQuery("#agent-condition-criteria .copilot-license-warning").length) {
				var hasFreddyRole = false;
				jQuery('#agent-condition-criteria .filter-selected [name="name"]').each(function() {
					if (freddyCopilotConfig.freddyAIRoleIds.includes(this.value)) {
						hasFreddyRole = true;
					}
				});
				if (!hasFreddyRole) {
					jQuery("#agent-condition-criteria .copilot-license-warning").remove();
					jQuery('#workspace_groups-submit').attr('disabled', false);
				}
			}
		});
		
		var computedOptions = userFilters.processFilterOptions(options, rolesOpts),
			filterOptions = computedOptions.filterOptions,
			rolesOpts = computedOptions.rolesOpts;
		$('#agent-condition-criteria').conditionFilter(filterOptions);

		if (rolesOpts.select2RowOpts.isSameAgent && rolesOpts.isEditPage) {
			$('#agent-condition-criteria').off('click.filter').addClass('self-disabled');
			$('#agent-condition-criteria_btn').addClass('disabled');
			if (rolesOpts.existingRoles.length !== 0) {
				$('#agent-condition-criteria_btn').remove();
				$('#agent-condition-criteria').removeClass('tooltip')
				$('.filter').addClass('tooltip').attr({ 'data-original-title': I18n.t('js_translations.filter_component.agent_operators.edit_role_permission') });
			}
			else if (rolesOpts.existingRoles.length == 0) {
				$('#agent-condition-criteria').addClass('tooltip').attr({'data-original-title': I18n.t('js_translations.filter_component.agent_operators.edit_role_permission') });
			}
		}
		if (rolesOpts.isDeactiveUser) {
			$('#agent-condition-criteria').find('.filter-row .filter, .remove-filter-row, .add-filter-row').addClass('disabled');
		}

		// remove excluded roles from fieldsJSON
		function cleanFieldsJSON(opts) {
			if (rolesOpts.excludedRoles) {
				newFieldsJSON = opts.fieldsJSON.filter(function(role){
					return !rolesOpts.excludedRoles.includes(role.name);
				});
				opts.fieldsJSON = newFieldsJSON;
			}
			if (rolesOpts.excludeAdminRoles) {
				opts.fieldsJSON = opts.fieldsJSON.filter(function(role){
					return !rolesOpts.excludeAdminRoles.includes(+role.name);
				});
			}
		}

		var IT_SUPERVISOR_ROLE_ID = '', WS_ADMIN_ROLE_ID = '', BUSINESS_TEAM_SUPERVISOR_ROLE_ID = '';
		filterOptions.fieldsJSON.forEach(function(item) {
			switch(item.internal_name) {
				case "it_supervisor":
					IT_SUPERVISOR_ROLE_ID = Number(item.name);
					break;
				case "workspace_admin": 
					WS_ADMIN_ROLE_ID = Number(item.name);
					break;
				case "business_team_supervisor":
					BUSINESS_TEAM_SUPERVISOR_ROLE_ID = Number(item.name);
					break;
			}
		});
		// Save Workspace Roles
		$('#workspace_groups-submit').off('click').on('click', function () {
			$agentFilter = $('#agent-condition-criteria');
			var getDataOpts = {
				'get_data': true,
				'fieldsJSON': filterOptions.fieldsJSON,
				'no_value_ops_list': filterOptions.no_value_ops_list,
				'multiSelectOps_list': "['2']"
			};
			var rolesData = $agentFilter.conditionFilter(getDataOpts);

			// CHECK FOR ROLES VALIDATION ERRORS
			if ($('#agent-condition-criteria').find('.filter-error').length !== 0) {
				return
			}
			rolesData = rolesData.map(function (obj) {
				var data = {
					'role_id': +obj.name,
					'assignment_scope': AGENT_SHOW_CONSTANTS.role_scopes[obj.operator],
				}
				if (obj.value) {
					data['groups'] = obj.value;
				}
				return (data)
			});

			rolesData.forEach(function (item) {
				if (item.assignment_scope === "specified_groups") {
					for (var i = 0; i < item.groups.length; i++) {
						item.groups[i] = parseInt(item.groups[i]);
					}
				}
			})

			var payload = {
				"roles": rolesData,
				"workspace_id": workspaceFilters.current_ws_id
			};

			if (is_msp_client_acl) {
				var result = methods.applyWorkspaceToRoles(payload.workspace_id, payload.roles);
				payload.workspace_id = result.workspaceId;
				payload.roles = result.roles;
			}

			payload.ui = {
				update_roles_dom: true,
				// Combined roles+groups side modal => refresh both. Groups-only UI can skip roles/groups as needed.
				update_groups_dom: !hide_workspace_info,
				close_modal: true
			};

			// Value from db
			var rolesMapSaved = userFilters.roles_and_groups_response && userFilters.roles_and_groups_response.roles_and_scope.map(function (item) {
				return item.role_id;
			});

			// Value that's under edit
			var rolesMapDraft = rolesData.map(function (item) {
				return item.role_id;
			});

			var options = {
				IT_SUPERVISOR_ROLE_ID: IT_SUPERVISOR_ROLE_ID,
				WS_ADMIN_ROLE_ID: WS_ADMIN_ROLE_ID,
				BUSINESS_TEAM_SUPERVISOR_ROLE_ID: BUSINESS_TEAM_SUPERVISOR_ROLE_ID,
				agentType: agent_license_type,
				agentName: elevationConfig.agentName,
				isEsmCloudType: elevationConfig.isEsmCloudType
			}
			var elevationProcessor = new ElevationProcessor(workspaceFilters.is_ws_addition, rolesMapSaved, rolesMapDraft, options);
			
			var promotion = elevationProcessor.isPromotion();
			var demotion = elevationProcessor.isDemotion();
			if (promotion || demotion) {
				var contentType = promotion ? 'elevation' : 'demotion';
				elevationProcessor.showElevationModal(contentType)
					.then(function() {
						methods.prepareGroupsPayload(payload); // Case 3: Flag ON - Elevation/demotion happened
					})
					.catch(function() {/** Empty catch to prevent an uncaught exception */})
				return;
			}
			methods.prepareGroupsPayload(payload); // Case 1: Current prod behaviour
		});
	
		/**
		 * Case 1: Agent type - it_agent, roles to disable: [IT supervisor, workspace admin]
		 * Case 2: Agent type - business_agent, roles to disable: [Business team supervisor, IT supervisor, workspace admin]
		 */
		if (rolesOpts.agentSoleManager) {
			var disableRolesConfig = {
				'it_agent': [WS_ADMIN_ROLE_ID, IT_SUPERVISOR_ROLE_ID],
				'business_agent': [WS_ADMIN_ROLE_ID, IT_SUPERVISOR_ROLE_ID, BUSINESS_TEAM_SUPERVISOR_ROLE_ID]
			}
			if (elevationConfig.isEsmCloudType) disableRolesConfig['it_agent'].push(BUSINESS_TEAM_SUPERVISOR_ROLE_ID);
			disableRolesConfig[agent_license_type].forEach(function(roleId) {
				var removeRowBtn = jQuery('#agent-condition-criteria .filter-selected[value="'+roleId+'"]').closest('.filter-row').find('.rounded-minus-icon').attr('disabled', true)
				removeRowBtn.attr('data-original-title', I18n.t('js_translations.workspace.agents.edit_workspace_modal.disable_role_removal_tooltip', { agent_name: agent_name }));
				removeRowBtn.addClass('tooltip');
			});
		}
		jQuery('#agent-sole-manager-banner').html('<span>'+ I18n.t('js_translations.workspace.agents.edit_workspace_modal.required_roles_banner.'.concat(is_business_agent || elevationConfig.isEsmCloudType ? 'business_agent' : 'it_agent'), { agent_name: agent_name, url: 'https://support.freshservice.com/en/support/solutions/articles/50000011361-workspace-managers#Restricted-workspace%3A-key-considerations' }) +'</span>');
		jQuery('#agent-sole-manager-banner').toggleClass('hide', !rolesOpts.agentSoleManager);
	}

	methods.groupsFilterInit = function (options, rolesOpts) {
		var computedOptions = userFilters.processFilterOptions(options, rolesOpts),
			filterOptions = computedOptions.filterOptions,
			rolesOpts = computedOptions.rolesOpts;

		rolesOpts.select2RowOpts.filterOpts = filterOptions;
		methods.select2ConstructRow = new select2RowConstruct();
		methods.select2ConstructRow.init(rolesOpts.select2RowOpts);

		if (rolesOpts.type === 'groups_only' && hide_workspace_info) {
			$('#agent-condition-criteria').addClass('hide');
			$('.roles-header-container').addClass('hide');
			
		$('#workspace_groups-submit').off('click').on('click', function () {
			var res = userFilters.roles_and_groups_response || {};
			var $workspaceGroups = $('#workspace_groups');
			var currentWorkspaceId = $workspaceGroups.data('workspace_id');
				
				var transformedRoles = (res.roles_and_scope || []).map(function(role) {
					var transformedRole = {
						role_id: role.role_id,
						assignment_scope: AGENT_SHOW_CONSTANTS.role_scopes[role.scope],
						workspace_ids: role.workspace_ids
					};

					if (role.scope === GROUP_SCOPE_ID && role.group_id && role.group_id.length) {
						transformedRole.groups = role.group_id.map(function(groupId) {
							return parseInt(groupId, 10);
						});
					}
					return transformedRole;
				});

				methods.prepareGroupsPayload({
					roles: transformedRoles,
					workspace_id: currentWorkspaceId,
					ui: { update_roles_dom: false, update_groups_dom: true, close_modal: true }
				});
			});
		}
	}

	methods.prepareGroupsPayload = function (roles_payload) {
		
		if (is_msp_client_acl && show_ws_sections) {
			var mwResult = methods.applyWorkspaceToRoles(roles_payload.workspace_id, roles_payload.roles);
			roles_payload.workspace_id = mwResult.workspaceId;
			roles_payload.roles = mwResult.roles;
		}

		groups_data = methods.select2ConstructRow.getListData();
		var groups = { groups: groups_data, roles: roles_payload, workspace_id: roles_payload.workspace_id };
		if (roles_payload && roles_payload.ui) {
			groups.ui = roles_payload.ui;
		}
		if(!show_ws_sections){
			if(is_business_agent){
				groups['workspace_id'] = primary_workspace_id;
				workspaceFilters.mapWorkspaceToUser(groups);
			}
			else{
				if(agent_permissions_global) {
					var globalRoles = groups.roles && groups.roles.roles;
					if (is_msp_client_acl) {
						var globalRes = methods.applyWorkspaceToRoles(global_workspace_id, globalRoles);
						globalRoles = globalRes.roles;
					}
					workspaceFilters.mapWorkspaceToUser({groups: groups_data, workspace_id:global_workspace_id, roles:{roles: globalRoles}, ui: groups.ui});
				} else {
					var admin_roles = groups.roles.roles.filter(function(item){
						return workspace_admin_roles.includes(item.role_id);
					});
					var data_roles = groups.roles.roles.filter(function(item){
						return !workspace_admin_roles.includes(item.role_id);
					});
					if (is_msp_client_acl) {
						admin_roles = admin_roles.map(function(role) {
							role.workspace_ids = [global_workspace_id];
							return role;
						});
						
						data_roles = data_roles.map(function(role) {
							role.workspace_ids = [primary_workspace_id];
							return role;
						});
					}
					workspaceFilters.mapWorkspaceToUser({groups: {observer_of: [], member_of:[]}, workspace_id:global_workspace_id, roles:{roles: admin_roles}, ui: groups.ui});
					workspaceFilters.mapWorkspaceToUser({groups: groups_data, workspace_id:primary_workspace_id, roles:{roles: data_roles}, ui: groups.ui});
				}
			}
		}
		else{
			workspaceFilters.mapWorkspaceToUser(groups);

		}
	}

	methods.generateRolesDOM = function (res, workspace_id) {
		var $container = $('#workspace-roles-' + workspace_id);
		$container.find('.roles-item').remove();
		
		var roleCount = (res && res.length) || 0;
		var roles_sliced = (res && res.length) ? res.slice(0, 4) : [];
		var show = [];
		
		if (hide_workspace_info) {
			workspaceFilters.toggleClientRolesEmptyState(workspace_id, roleCount);
		}
		
		if (res && res.length) {
			workspaceFilters.updateElevatedPermissions(workspace_id);
			
			for (var i = 0; i < res.length; i++) {
				workspaceFilters.getElevatedBlockedPermissions(res[i], workspace_id);
			}
			
			for (var i = 0; i < roles_sliced.length; i++) {
				show.push(workspaceFilters.displayElevatedRolesPermissions(workspace_id, roles_sliced[i].role_id));
				
				if (hide_workspace_info) {
					var tr = document.createElement('tr');
					tr.className = 'roles-item client-roles-table__row';
					var roleNameCell = '<td class="client-roles-table__cell role-name">' + roles_sliced[i].role_name + '</td>';
					var clientsCell = '<td class="client-roles-table__cell clients-list">' + endash + '</td>';
					var scopeCell = '<td class="client-roles-table__cell scope-info">';
					
					scopeCell += '<span class="group-name">' + USER_ROLES_SCOPES[roles_sliced[i].scope] + '</span>';
					if (roles_sliced[i].scope === GROUP_SCOPE_ID && roles_sliced[i].group_id && roles_sliced[i].group_id.length) {
						scopeCell += ' ';
						roles_sliced[i].group_id.forEach(function (item, index) {
							if (index !== 0) scopeCell += ', ';
							scopeCell += groups_name_map[item];
						});
					}
					scopeCell += '</td>';
					
					tr.innerHTML = roleNameCell + clientsCell + scopeCell;
					$container.append(tr);
				} else {
					var li = document.createElement('div');
					li.className = 'roles-item';
					li.innerHTML = '<span class="text-type">' + roles_sliced[i].role_name + '</span> <span class="text-access">' + USER_ROLES_SCOPES[roles_sliced[i].scope] + '</span>';
					
					if (roles_sliced[i].group_id && roles_sliced[i].group_id.length) {
						roles_sliced[i].group_id.forEach(function (item, index) {
							if (index !== 0) li.append(', ');
							else li.append(' ');
							li.append(groups_name_map[item]);
						});
					}
					$container.append(li);
				}
			}
			
			$('#elvated-permissions-banner_'+workspace_id).toggleClass('hide', show.indexOf(true) == -1);
			workspaceFilters.renderShowMore(res.length, '#workspace-roles-' + workspace_id, 4, workspace_id);
		} else {
			workspaceFilters.renderShowMore(0, '#workspace-roles-' + workspace_id, 4, workspace_id);
			$('#elvated-permissions-banner_'+workspace_id).addClass('hide');
			
			if (hide_workspace_info) {
				var tr = document.createElement('tr');
				tr.className = 'roles-item client-roles-table__row';
				tr.innerHTML = '<td class="client-roles-table__cell" colspan="3">' + endash + '</td>';
				$container.append(tr);
			} else {
				var li = document.createElement('div');
				li.className = 'roles-item';
				li.innerHTML = endash;
				$container.append(li);
			}
		}
	}

	methods.generateGroupsDOM = function (res, workspace_id) {
		$('#workspace_groups-cancel').click();
		$('#member-groups-' + workspace_id).find('.group-item').remove();
		$('#observer-groups-' + workspace_id).find('.group-item').remove();
		if (res.member_of.length) {
			// SLICING HERE BY 4 AS WE NEED TO DISPLAY SHOW MORE
			var member_of_sliced = res.member_of.slice(0, 4);
			for (var i = 0; i < member_of_sliced.length; i++) {
				var li = document.createElement('div');
				li.className = 'group-item';
				li.innerHTML = groups_name_map[res.member_of[i].agent_group.group_id];
				$('#member-groups-' + workspace_id).append(li);
			}
			workspaceFilters.renderShowMore(res.member_of.length, '#member-groups-' + workspace_id, 4, workspace_id)
		}
		else if (res.member_of.length === 0) {
			var li = document.createElement('div');
			li.className = 'group-item';
			li.innerHTML = endash;
			$('#member-groups-' + workspace_id).append(li);
			workspaceFilters.renderShowMore(res.member_of.length, '#member-groups-' + workspace_id, 4, workspace_id)
		}
		if (res.observer_of.length) {
			// SLICING HERE BY 4 AS WE NEED TO DISPLAY SHOW MORE
			var observer_of_sliced = res.observer_of.slice(0, 4);
			for (var i = 0; i < observer_of_sliced.length; i++) {
				var li = document.createElement('div');
				li.className = 'group-item';
				li.innerHTML = groups_name_map[res.observer_of[i].agent_group.group_id];
				$('#observer-groups-' + workspace_id).append(li);
			}
			workspaceFilters.renderShowMore(res.observer_of.length, '#observer-groups-' + workspace_id, 4, workspace_id)
		}
		else if (res.observer_of.length === 0) {
			var li = document.createElement('div');
			li.className = 'group-item';
			li.innerHTML = endash;
			$('#observer-groups-' + workspace_id).append(li);
			workspaceFilters.renderShowMore(res.observer_of.length, '#observer-groups-' + workspace_id, 4, workspace_id)
		}
		workspaceFilters.updateGroupSectionTitles(workspace_id, res.member_of.length, res.observer_of.length);
		workspaceFilters.setRolesAndGroupsHeight(workspace_id);
	}

	methods.resetGroupsFilter = function () {
		if(is_agent_assignability_enabled){
			$('#member_table, #observer_table').addClass('hide');
			$('#member_table_list, #observer_table_list').empty();
		}
		else{
			$('#all_groups_table_list').empty();
		}
		$(document).off(".select2_row_construct");
		$('#add_agents_list').off('click');
	}

	methods.attachHeaderScrollShadow = function() {
		$('#workspace_groups .modal-body').off('scroll').on('scroll',  _.debounce(function(){
			$('#workspace_groups .modal-header').toggleClass('make-as-sticky', $(this).scrollTop() != 0);
		}, 50));
	}

	return methods;
})(jQuery);
