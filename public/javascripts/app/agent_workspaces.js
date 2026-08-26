var workspaceFilters = (function ($) {
  // Used in Unmap Workspace Side Modal when Sole Leader Groups are greater than 5
  var SHOW_MORE_COLLAPSE_LIMIT = 4;
  var methods = {
    data: {},
    show_elevated_permission_ws: null,
  };

  var endash = '&#8211;';

  var groups_name_map = {};
  var loaded_workspaces = [];
  var elevated_permissions = {};
  var global_data = [];
  var sole_leader_groups = [];
  var AG_PRIVILEGES = [
    'view_adm_bsm_ag',
    'create_adm_bsm_ag',
    'edit_adm_bsm_ag',
    'delete_adm_bsm_ag',
  ];

  methods.shouldHidePrivilege = function (privilege) {
    return !is_itam_powered_from_device42 && AG_PRIVILEGES.indexOf(privilege) !== -1;
  };

  methods.getRenderablePrivileges = function (privileges) {
    return (privileges || []).filter(function (privilege) {
      return !methods.shouldHidePrivilege(privilege);
    });
  };

  methods.hasRenderablePrivileges = function (privileges) {
    return methods.getRenderablePrivileges(privileges).length !== 0;
  };

  methods.setData = function (data) {
    methods.data = data
    if ($.isEmptyObject(groups_name_map)) {
      methods.createGroupNameMap(data.groups_map);
    }
  };

  methods.createGroupNameMap = function (groups_map) {
    groups_map.forEach(function (item) {
      groups_name_map[item.group.id] = item.group.name;
    });
  };

  methods.attachEvents = function () {

    $(document).on("click", '.accordion-btn:not(.actions-restricted)', function (e) {
      var panel = this.nextElementSibling,
        current_workspace_id = $(this).attr('data-id'),
        workspace_container = $('#workspace-' + current_workspace_id);

      if (!loaded_workspaces.includes(current_workspace_id)) {
        methods.fetchWorkspaceRoles(current_workspace_id);
      }

      this.classList.toggle("active");

      if (panel.style.display === "block") {
        panel.style.display = "none";
        $(this).removeClass('accordion-open');
        workspace_container.find(".panel").removeClass('panel-open');
        workspace_container.find('.accordion-toggle').addClass("ficon-arrow-down")
        workspace_container.find('.accordion-toggle').removeClass("ficon-arrow-up")
      } else {
        panel.style.display = "block";
        $(this).addClass('accordion-open');
        workspace_container.find('.accordion-toggle').removeClass("ficon-arrow-down")
        workspace_container.find('.accordion-toggle').addClass("ficon-arrow-up")
        workspace_container.find(".panel").addClass('panel-open');
      }
    });

    $(document).on("click", ".delete-workspace", function (e) {
      var workspace_id = $(this).data().workspace_id;
      sole_leader_groups = methods.validateSoleGroupLeaders(workspaceFilters.data.user_details.id,workspace_id);
      var workspace_to_delete = workspaceFilters.data.response.filter(function (item) {
        return item.workspace.display_id === workspace_id;
      });
      $('#unmap-agent-ws-modal-trigger').trigger('click');
      var unmap_agent_ws_modal_body = $('#unmap-agent-ws-modal .modal-body');
      var unmap_agent_ws_modal_header = $('#unmap-agent-ws-modal .modal-header');
      unmap_agent_ws_modal_header.find('.title').remove();
      unmap_agent_ws_modal_body.empty();
      unmap_agent_ws_modal_header.append('<div class="title">'+I18n.t("js_translations.workspace.agents.delete_workspace_title", { name: workspaceFilters.data.user_details.name, email: workspaceFilters.data.user_details.email, workspace_name: workspace_to_delete[0].workspace.name })+'</div>');
      var name = workspaceFilters.data.user_details.name;
      var email = workspaceFilters.data.user_details.email;
      var workspaceName = ItilUtil.sanitizeHTML(workspace_to_delete[0].workspace.name);

      var content = `
        <ul class="mt16 mb16 unmap-info-text">
          <li class="mb16 ml16">${I18n.t('js_translations.workspace.agents.delete_workdspace_content_1', { name, email, workspace_name: workspaceName })}</li>
          <li class="ml16 mb16">${I18n.t('js_translations.workspace.agents.delete_workdspace_content_2', { name, email, workspace_name: workspaceName })}</li>
          ${window.reportManageAccessEnabled ? `<li class="ml16">${I18n.t('js_translations.workspace.agents.delete_workdspace_content_3', { name })}</li>` : ''}
        </ul>
      `;
      unmap_agent_ws_modal_body.append(content);

      if(sole_leader_groups.length === 0){
        $('#unmap-agent-ws-modal-submit').removeClass('disabled').off().on('click', function(){
          methods.confirmDeleteWorkspace(workspace_to_delete[0]);
        });
      }else{
        var sole_leader_groups_container = document.createElement('div');
        var sole_leader_groups_container_ul = document.createElement('ul');
        sole_leader_groups_container_ul.className = 'res-list pt8';
        sole_leader_groups_container.className = 'sole-group-leader p16';
        sole_leader_groups_container.innerHTML = '<span class="ficon-warning-rounded mr8"></span><div class="container inline-block break-word">'+I18n.t("js_translations.workspace.agents.sole_group_leader_warning")+'</div>';
        var html = '';
        sole_leader_groups.forEach(function(item, index){
          html += `<li class='${index < SHOW_MORE_COLLAPSE_LIMIT ? '' : 'hide'}'>`+`<a href=${item.group_edit_url}>`+item.text+'<a/>'+'</li>';
        });
        $(sole_leader_groups_container_ul).append(html);
        $(sole_leader_groups_container).append(sole_leader_groups_container_ul);
        unmap_agent_ws_modal_body.append(sole_leader_groups_container);
        $('#unmap-agent-ws-modal-submit').addClass('disabled');
        if(sole_leader_groups.length > SHOW_MORE_COLLAPSE_LIMIT){
          $(sole_leader_groups_container_ul).append(`<div id="show-more-sole-leader-groups" class="show-more">${I18n.t('js_translations.workspace.agents.show_more_groups', {number_groups: sole_leader_groups.length-SHOW_MORE_COLLAPSE_LIMIT})}</div>`)
        }
        $('#show-more-sole-leader-groups').on('click', function(){
          $(".sole-group-leader li").removeClass('hide');
          $(this).addClass("hide");
        })
      }
      e.stopPropagation();
    })

    $(document).on('change', '.select-workspace', function () {
      var workspace = $(this).select2('data');
      if (workspace) {
        $('#group-member-component').removeClass('groups-role-disabled');
        $("#group-member-component :input").prop("disabled", false);
        userFilters.fetchRolesAndGroups(workspace.display_id, 'workspace_groups_roles', false);
        methods.current_ws_id = workspace.display_id;
        $('#agent-condition-criteria').removeClass('disabled');
      }
      else {
        $("#group-member-component :input").prop("disabled", true);
        $('#agent-condition-criteria').addClass('hide')
        $('#group-member-component').addClass('groups-role-disabled');
        $('#agent-condition-criteria').addClass('hide');
      }
    });

    $(document).on('click', '#add-workspaces-new', function () {
      $('#workspace-group-trigger').trigger('click');
      $('#member_table_list').empty();
      $('#observer_table_list').empty();
      $("#group-member-component :input").prop("disabled", true);
      $('#group-member-component').addClass('groups-role-disabled');
      methods.is_ws_addition = true;
      $(".select-workspace").val(null).trigger("change");
      $('#agent-condition-criteria').addClass('disabled');
      methods.renderWSModalHeader();
      jQuery("#workspace_groups").removeAttr('tabindex');
      setTimeout(function () {
        $('.select-workspace').select2('open');
      }, 500);
    });
 

    //OPEN FIRST ACCORDION ON LOAD 
    $('.agent-ws-accordion-wrapper').first().find('.accordion-btn:not(.actions-restricted)').trigger('click');
    //CHECK FOR EMPTY WORKSPACE
    methods.renderNoWorkspace();

    $('.edit-ws-modal').on('hidden.bs.modal', function () {
      methods.is_ws_addition = false;
    });
  };

  methods.populatePermissionsModal = function(){
    var roles_list = $('#roles-elevated-permissions-content ul');
    roles_list.empty();
    var workspace_id = show_ws_sections ? methods.show_elevated_permission_ws : primary_workspace_id;
    elevated_permissions[workspace_id].forEach(function (item){
      if(elevated_permissions[workspace_id+''+item.role_id]){
        var option= '<div class="elevated-role-container"><li><div class="entity-item w100 mb10">' +
        item.role_name + ' ' + USER_ROLES_SCOPES[item.scope] +'</div></li><div>'+methods.createElevatedPermissionsHTML(item, methods.show_elevated_permission_ws)+'</div></div>';
        jQuery(roles_list).append(option);
      }
  });
  }

  methods.createElevatedPermissionsHTML = function (permissions_data, workspace){
    var workspace_name;
    var privileges = [];
    if(show_ws_sections){
        workspace_name = workspaceFilters.data.all_workspaces.filter(function(item){
        return item.workspace.display_id == workspace
      })[0].workspace.name;
    }
    else{
        workspace_name = primary_workspace_name;
    }
    
    var html = '';
    if(permissions_data){
      privileges = methods.getRenderablePrivileges(permissions_data.account_level_elevated);
      if(privileges.length){
        html1 = '<div class="help-text elevated-account-permissions">' + I18n.t("js_translations.workspace.agents."+( permissions_data.assignment_scope === "assigned_items" ? "account_items_elevate" : "account_group_elevate"), {workspace_name:workspace_name}) +'</div>'
        privileges.forEach(function(item){
        html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
      privileges = methods.getRenderablePrivileges(permissions_data.workspace_level_elevated);
      if(privileges.length){
        html1 = '<div class="help-text ws-level-elevated-permissions">' + I18n.t("js_translations.workspace.agents."+( permissions_data.assignment_scope === "assigned_items" ? "workspace_items_elevate" : "workspace_group_elevate"), {workspace_name:workspace_name}) +'</div>'
        privileges.forEach(function(item){
        html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
      privileges = methods.getRenderablePrivileges(permissions_data.business_agent_blocked_privileges);
      if(privileges.length){
        var html1 = '<div class="help-text account-level-blocked-report">'+I18n.t("js_translations.workspace.agents.business_agent_blocked_privileges")+'</div>'
        privileges.forEach(function(item){
          html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
      privileges = methods.getRenderablePrivileges(permissions_data.business_ws_blocked_privileges);
      if(privileges.length){
        var html1 = '<div class="help-text account-level-blocked-report">'+I18n.t("js_translations.workspace.agents.business_ws_blocked_privileges")+'</div>'
        privileges.forEach(function(item){
          html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
      privileges = methods.getRenderablePrivileges(permissions_data.business_agent_it_ws_blocked_privileges);
      if(privileges.length){
        var html1 = '<div class="help-text account-level-blocked-report">' + I18n.t("js_translations.workspace.agents.business_agent_it_ws_blocked_privileges") + '</div>';
        privileges.forEach(function(item){
          html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
      privileges = methods.getRenderablePrivileges(permissions_data.account_level_blocked);
      if(privileges.length){
        var html1 = '<div class="help-text account-level-elevated-report">'+ I18n.t("js_translations.workspace.agents.account_level_blocked") +'</div>'
        privileges.forEach(function(item){
          html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
      privileges = methods.getRenderablePrivileges(permissions_data.workspace_level_report_elevated);
      if(privileges.length){
        var html1 = '<div class="help-text account-level-elevated-report">'+ I18n.t("js_translations.workspace.agents.workspace_level_report_elevate") +'</div>'
        privileges.forEach(function(item){
          html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
      privileges = methods.getRenderablePrivileges(permissions_data.account_level_report_elevated);
      if(privileges.length){
        var html1 = '<div class="help-text account-level-elevated-report">'+ I18n.t("js_translations.workspace.agents.account_level_report_elevate") +'</div>'
        privileges.forEach(function(item){
          html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
      privileges = methods.getRenderablePrivileges(permissions_data.account_level_report_blocked);
      if(privileges.length){
        var html1 = '<div class="help-text account-level-blocked-report">'+I18n.t("js_translations.workspace.agents.account_level_report_blocked")+'</div>'
        privileges.forEach(function(item){
          html1 += methods.getPrivilegeName(item);
        })
        html += '<div class="elevated-permissions"><ul>'+html1+'</ul></div>';
      }
    }
    return html;
  }

  methods.getPrivilegeName = function (item) {
    if (methods.shouldHidePrivilege(item)) {
      return '';
    }
    var isNewGenPmPrivilege = is_new_gen_pm_enabled && fr_projects_privileges.includes(item);
    return '<li>'+I18n.t(( isNewGenPmPrivilege ? "admin.roles.privilege.fr_" : "admin.roles.privilege." ) + item)+'</li>'
  }

  var normalizeGroups = function (groupsList) {
    return (groupsList || []).map(function (item) {
      var agentGroup = item.agent_group || {};
      return {
        group_id: agentGroup.group_id,
        leader: agentGroup.leader,
        restricted_group: agentGroup.restricted_group,
      };
    });
  };

  methods.mapWorkspaceToUser = function (payload) {
    var data = {
      observer_of: payload.groups.observer_of,
      member_of: payload.groups.member_of,
      roles: payload.roles.roles,
      workspace_id: payload.workspace_id
    };
    if (userFilters.isSameAgent) {
      delete data.roles;
    }
    privateApiAjax({
      url: API_V2_PATH + '/agents/' + agent_id + '/map_workspace_groups_and_roles',
      type: 'PUT',
      data: ItilUtil.jsonStringifyWrapper(data),
      async: false,
      success: function (res) {
        var ui = (payload && payload.ui) || {};
        var updateRolesDom = ui.update_roles_dom !== false;
        var updateGroupsDom = ui.update_groups_dom !== false;

        if (is_msp_client_acl && !show_ws_sections && res) {
          userFilters.roles_and_groups_response.member_of = normalizeGroups(res.member_of);
          userFilters.roles_and_groups_response.observer_of = normalizeGroups(res.observer_of);
        }

        if (!methods.is_ws_addition) {
          toastr.success(I18n.t("js_translations.workspace.agents.changes_updated_succesfully"));
        }
        if (methods.is_ws_addition) {
          methods.initialiseWorkspaceDrop(methods.current_ws_id);
          methods.renderNoWorkspace(workspaceFilters.data.response);
          methods.is_ws_addition = false;
          loaded_workspaces.push(methods.current_ws_id.toString());
          toastr.success(I18n.t("js_translations.workspace.agents.workspace_roles_groups_map_success"));
          $('.agent-ws-accordion-wrapper').last().find('.accordion-btn').trigger('click');
        }
        if(!agent_permissions_global && !show_ws_sections && payload.workspace_id == 1){
         global_data = res.roles_info;
        }
        else{
          var wsIdForDom = methods.current_ws_id || payload.workspace_id;

          if (updateRolesDom) {
            userFilters.generateRolesDOM(res.roles_info.concat(global_data), wsIdForDom);
          }

          if (updateGroupsDom) {
            userFilters.generateGroupsDOM(res, wsIdForDom);
          } else if (ui.close_modal && $('#workspace_groups-cancel').length) {
            $('#workspace_groups-cancel').click();
          }
        }
      },
      error: function (res) {
        var errors = (res.responseText && res.responseText.indexOf('errors') !== -1) ? JSON.parse(res.responseText).errors : [];
        if(errors.length > 0) {
          toastr.error(errors[0].message);
        }else{
          toastr.error(I18n.t("js_translations.common.something_went_wrong"));
        } 
      }
    });
  };

  methods.getElevatedBlockedPermissions = function (res, workspace_id) {
      var ws_id = show_ws_sections ? workspace_id : primary_workspace_id;
      if (elevated_permissions[ws_id]){
        elevated_permissions[ws_id].push(res);
      }else{
        elevated_permissions[ws_id] = [];
        elevated_permissions[ws_id].push(res);
      }
      var elevated_permissions_present = methods.hasRenderablePrivileges(res['account_level_blocked']) || methods.hasRenderablePrivileges(res['account_level_report_blocked']) || methods.hasRenderablePrivileges(res['account_level_elevated']) || methods.hasRenderablePrivileges(res['workspace_level_elevated']) || methods.hasRenderablePrivileges(res['account_level_report_elevated']) || methods.hasRenderablePrivileges(res['workspace_level_report_elevated'])
      elevated_permissions[ws_id+''+res.role_id] = elevated_permissions_present;
  }

  methods.getElevatedPermissionsRequest = function(){
    privateApiAjax({
      url: API_V2_PATH + "/agents/"+agent_id+"/get_list_of_elevated_and_blocked_permission",
      async: false,
      success: function (res) {
        elevated_permission_res = res;
      },
      error: function (res) {
        elevated_permission_res = {};
        toastr.error(I18n.t("js_translations.common.something_went_wrong"));
      }
    });
    return elevated_permission_res;
  }


  //Initialise New Workspace Dropdown
  methods.initialiseWorkspaceDrop = function (newWorkspace, deletedWorkspace) {
    var selectedWorkspaes = [];
    var new_workspace = [];
    // Add new workspace to local response
    if (newWorkspace) {
      new_workspace = workspaceFilters.data.all_workspaces.filter(function (item) {
        return item.workspace.display_id === parseInt(newWorkspace)
      })
      workspaceFilters.data.response.push(new_workspace[0]);
      if (new_workspace[0].workspace) {
        new_workspace[0].workspace.edit_access = true;
        new_workspace[0].workspace.can_view_agents = true;
      }

      var wsData = new_workspace[0].workspace;
      setPermissionsOnWS(wsData);
      $('.content-wrapper-workspaces .accordion').append(HBSUtils.getPartials('agents')['_workspace_details']({
        workspace: wsData,
        can_edit: workspaceFilters.data.can_edit,
        show_ws_sections: show_ws_sections
      }))
    }
    if (deletedWorkspace) {
      workspaceFilters.data.response = workspaceFilters.data.response.filter(function (obj) {
        return obj.workspace.display_id !== deletedWorkspace
      })
    }
    workspaceFilters.data.response.forEach(function (item) {
      selectedWorkspaes.push(item.workspace.display_id)
    })
    // Reinitialise Dropdown
    var unselectedWorkspaces = workspaceFilters.data.all_workspaces.filter(function (obj) {
      workspaceFilters.setWorkspaceLogo(obj);
      return obj.workspace.display_id !== 1 && !selectedWorkspaes.includes(obj.workspace.display_id)
    })

    var unselcted = unselectedWorkspaces.map(function (item) { return item.workspace });
    $('.select-workspace').select2({
      data: { results: unselcted, text: function (item) { return item.name; } },
      formatResult: function (item) {
        return '<div>' + HBSUtils.getPartials('workspace')['_logo'](item) + '</div>'
      },
      formatSelection: function (item) {
        return '<div>' + HBSUtils.getPartials('workspace')['_logo']({
          name: item.name,
          logo_id: item.logo_id,
          workspace_logo: item.workspace_logo,
          preferences: item.preferences,
          logo_cls: 'small-drop'
        }) + '</div>'
      },
      placeholder: "--",
      dropdownCssClass: "mt2"
    });
  }


  methods.confirmDeleteWorkspace = function (workspace) {
    privateApiAjax({
      url: API_V2_PATH + '/agents/' + agent_id + '/unmap_workspace',
      type: 'PUT',
      data: ItilUtil.jsonStringifyWrapper({
        workspace_id: workspace.workspace.display_id
      }),
      success: function (res) {
        $('.agent-ws-accordion-wrapper#workspace-' + workspace.workspace.display_id).remove();
        $('.arcade-ws-accordion-wrapper#workspace-arcade-' + workspace.workspace.display_id).remove();
        $('#unmap-agent-ws-modal-cancel').click();
        methods.initialiseWorkspaceDrop(null, workspace.workspace.display_id);
        toastr.success(I18n.t("js_translations.workspace.agents.delete_success", { workspace_name: workspace.workspace.name }));
        methods.renderNoWorkspace(workspaceFilters.data.response)
      },
      error: function (res) {
        toastr.error(I18n.t("js_translations.common.something_went_wrong"));
      }
    });
  };

  methods.fetchWorkspaceRoles = function (id) {
    var url = API_V2_PATH + "/agents/" + agent_id + "/get_user_roles_with_scope_of_workspace";
    
    if (!hide_workspace_info) {
      url += "?workspace_id=" + id;
    }
    
    privateApiAjax({
      url: url,
      success: function (res) {
        loaded_workspaces.push(id);
        workspaceFilters.generateHTMLRolesGroups(res, id)
      },
      error: function (res) {
        toastr.error(I18n.t("js_translations.common.something_went_wrong"));
      }
    });
  }

  methods.generateHTMLRolesGroups = function (res, id, groups) {
    var groups_data = groups || groups_name_map;
    if (res.member_of.length) {
      var member_of_sliced = res.member_of.slice(0, 4);
      for (var i = 0; i < member_of_sliced.length; i++) {
        $('#member-groups-' + id).append(methods.createGroupsRolesHTML('group-item', { group: res.member_of[i], groups_data }, 'member', false));
      }
      methods.renderShowMore(res.member_of.length, '#member-groups-' + id, 4, id)
    }
    else if (res.member_of.length === 0) {
      $('#member-groups-' + id).append(methods.createGroupsRolesHTML('group-item', null, 'member', true));
      methods.renderShowMore(res.member_of.length, '#member-groups-' + id, 4, id)
    }
    if (res.observer_of.length) {
      var observer_of_sliced = res.observer_of.slice(0, 4);
      for (var i = 0; i < observer_of_sliced.length; i++) {
        $('#observer-groups-' + id).append(methods.createGroupsRolesHTML('group-item', { group: res.observer_of[i], groups_data }, 'observer', false));
      }
      methods.renderShowMore(res.observer_of.length, '#observer-groups-' + id, 4, id)
    }
    else if (res.observer_of.length === 0) {
      $('#observer-groups-' + id).append(methods.createGroupsRolesHTML('group-item', null, 'observer', true));
      methods.renderShowMore(res.observer_of.length, '#observer-groups-' + id, 4, id)
    }
    if (res.roles_and_scope.length) {
      var show = [], elevated_permission_res = {};
      elevated_permissions[id]=[];
      elevated_permission_res = methods.getElevatedPermissionsRequest();
      
      if (hide_workspace_info) {
        methods.renderClientSpecificRoles(res);
      } else {
        for (var i = 0; i < res.roles_and_scope.length; i++) {
          var elevatedPermission = _.find(elevated_permission_res[id], function(obj){ return obj.role_id == res.roles_and_scope[i].role_id });
          if(i<4){
            methods.getElevatedBlockedPermissions(elevatedPermission, id);
            show.push(methods.displayElevatedRolesPermissions(id, res.roles_and_scope[i].role_id));
            $('#workspace-roles-' + id).append(methods.createGroupsRolesHTML('roles-item', { role: res.roles_and_scope[i], USER_ROLES_SCOPES, groups_data }, null, false));
          }
          else {
            methods.getElevatedBlockedPermissions(elevatedPermission, id);
          }
        }
        $('#elvated-permissions-banner_'+id).toggleClass('hide', show.indexOf(true) == -1);
        methods.renderShowMore(res.roles_and_scope.length, '#workspace-roles-' + id, 4, id)
      }
    }
    else if (res.roles_and_scope.length === 0) {
      $('#elvated-permissions-banner_'+id).addClass('hide');
      if (hide_workspace_info) {
        $('#workspace-roles-' + id).html('<tr class="roles-empty-text"><td colspan="3">' + endash + '</td></tr>');
      } else {
        $('#workspace-roles-' + id).append(methods.createGroupsRolesHTML('roles-item', null, null, true));
      }
      methods.renderShowMore(res.roles_and_scope.length, '#workspace-roles-' + id, 4, id)
    }
    if (!show_ws_sections) {
      $('.panel').addClass('groups-roles-panel');
    }
    methods.updateGroupSectionTitles(id, res.member_of.length, res.observer_of.length);
    var rolesCount = (res.roles_and_scope || []).length;
    methods.toggleClientRolesEmptyState(id, rolesCount);
    methods.setRolesAndGroupsHeight(id);
  }

  methods.renderNoWorkspace = function () {
    if (workspaceFilters.data.response.length === 0) {
      $(document).find('#add-workspaces-new').addClass('hide');
      var html = "<div class='no-workspace'>" + "<span class='agent-text muted'>" + I18n.t("js_translations.workspace.agents.no_workspace", {agent: agent_name}) + "</span>";
      if (has_agent_edit_access) {
        html += '<div class="mt16"><a id="add-workspaces-new" class="add-text semi-bold" href="javascript:void(0)"><span class="ficon-plus-0 mr5"></span>' + I18n.t("js_translations.workspace.header.add_to_workspaces") + '</a></div>'
      }
      html += "</div>"
      $('.content-wrapper-roles').prepend(html);
    }
    else {
      $('.no-workspace').remove();
      $(document).find('#add-workspaces-new').removeClass('hide');
    }
  }

  methods.renderShowMore = function (count, element, max, workspace_id) {
    $(element + ' .show-more').remove();
    if (count > max) {
      var remaining_count = count - max;
      var html = '<div class="show-more"><a href="javascript:void(0)" class="show-more-text" data-workspace_id=' + workspace_id + '>&#43;' +
        remaining_count + ' ' + I18n.t('js_translations.more') + '</a></div>'
      $(element).append(html);
    }
  }

  methods.renderWSModalFooter = function() {
    if(reportManageAccessEnabled){
      var linkText = typeof I18n !== "undefined" ? I18n.t('js_translations.about_roles') : "About Roles";
		  var $aboutLink = $('<a href="https://support.freshservice.com/support/solutions/articles/154760-setting-agent-roles-and-permissions" class="footer-test-link" target="_blank" rel="noopener noreferrer"></a>').text(linkText);
		  var infoIcon = '<i class="ficon-new_window1 ml5 fsize-14"></i>';
		  $aboutLink.append(infoIcon); 
      $('.modal-footer').prepend($aboutLink);
    }
  }

  methods.renderWSModalHeader = function () {
    $('#workspace_groups .modal-header .ws-modal-header').remove();
    if (hide_workspace_info) {
      $('.select-workspace').addClass('hide');
      return;
    }
    if (show_ws_sections) {
      if (methods.is_ws_addition) {
        var html = '<div class="ws-modal-header"><div class="title">' +
          I18n.t("js_translations.workspace.agents.add_agent_to_workspace") +
          '</div><div class="help-text">' + I18n.t("js_translations.workspace.agents.add_agent_to_roles_group") +
          '</div><div class="ws-text">' + I18n.t("js_translations.workspace.agents.workspace") +
          '</div></div>';
        $('#workspace_groups .modal-header').prepend(html);
        $('.select-workspace').removeClass('hide');
      }
      else {
        var current_ws_details = workspaceFilters.data.response.filter(function (item) {
          return item.workspace.display_id === workspaceFilters.current_ws_id
        })[0];
        $('.select-workspace').addClass('hide');
        var html = '<div class="ws-modal-header"><div class="title">' +
          I18n.t("js_translations.workspace.agents.edit_workspace") +
          '</div><div class="help-text">' +
          I18n.t("js_translations.workspace.agents.edit_workspace_help_text") +
          '</div><div class="ws-text">' +
          I18n.t("js_translations.workspace.agents.workspace") +
          '</div>' + '<div class="ws-icon-container">' +
          HBSUtils.getPartials('workspace')['_logo'](current_ws_details.workspace) +
          '</div></div>';
        $('#workspace_groups .modal-header').prepend(html);
      }
    }
    else {
      var html = '<div class="ws-modal-header"><div class="title">' +
        I18n.t("js_translations.workspace.agents.groups_and_roles") +
        '</div></div>';
      $('#workspace_groups .modal-header').prepend(html);
      $('.select-workspace').addClass('hide');
    }
  };

  methods.createGroupsRolesHTML = function (class_name, res, type, is_empty) {
    if (class_name === 'group-item') {
      var li = document.createElement('div');
      li.className = 'group-item';
      if (!is_empty) {
        li.innerHTML = type === 'observer' ? res.groups_data[res.group.group_id] : res.groups_data[res.group.group_id];
      }
      else {
        li.innerHTML = li.innerHTML + endash;
      }
      return li
    }
    else if (class_name === 'roles-item') {
      var li = document.createElement('div');
      li.className = 'roles-item';

      if (!is_empty) {
        li.innerHTML = '<span class="text-type">' + res.role.role_name + '</span> <span class="text-access">' + res.USER_ROLES_SCOPES[res.role.scope] + '</span>';

        if (res.role.group_id && res.role.group_id.length) {
          res.role.group_id.forEach(function (item, index) {
            if (index !== 0) {
              li.append(', ');
            } else {
              li.append(' ');
            }
            li.append(res.groups_data[item]);
          });
        }
      } else {
        li.innerHTML = endash;
      }

      return li;
    }
  }

  methods.displayElevatedRolesPermissions = function(id, role){
    var ws_id = show_ws_sections ? id : primary_workspace_id;
    return elevated_permissions[ws_id+''+role];
  }

  methods.updateElevatedPermissions = function(id){
    var ws_id = show_ws_sections ? id : primary_workspace_id;
    elevated_permissions[ws_id] = [];
  }

  methods.setRolesAndGroupsHeight = function(ws_id){
    if (hide_workspace_info) {
      return;
    }
    
    $('#workspace-roles-block-'+ws_id).height('fit-content');		
    $('#member-groups-'+ws_id).height('fit-content');
    $('#observer-groups-'+ws_id).height('fit-content');
    var groupsHeight = $('#member-groups-'+ws_id).height() > $('#observer-groups-'+ws_id).height() ? $('#member-groups-'+ws_id).height() : $('#observer-groups-'+ws_id).height();
    var rolesHeight = $('#workspace-roles-block-'+ws_id).height();
    if(groupsHeight > rolesHeight){
      var rolesBannerHeight = $('#elvated-permissions-banner_'+ws_id)[0].offsetHeight;
      var heightToDeduct = rolesBannerHeight ? rolesBannerHeight + 18 : 8;
      $('#workspace-roles-'+ws_id).height(groupsHeight - heightToDeduct);
      $('#member-groups-'+ws_id).height(groupsHeight);
      $('#observer-groups-'+ws_id).height(groupsHeight);
    }
    else{
      $('#member-groups-'+ws_id).height(rolesHeight - 24);
      $('#observer-groups-'+ws_id).height(rolesHeight - 24);
    }
  }

  methods.updateGroupSectionTitles = function(ws_id, memberCount, observerCount) {
    var memberTitle = I18n.t('js_translations.workspace.agents.member_of_groups_with_count', { count: memberCount });
    var observerTitle = I18n.t('js_translations.workspace.agents.observer_of_groups_with_count', { count: observerCount });

    $('#member-groups-' + ws_id + ' .group-title').text(memberTitle);
    $('#observer-groups-' + ws_id + ' .group-title').text(observerTitle);
    methods.toggleClientGroupsEmptyState(ws_id, memberCount, observerCount);
  };

  methods.toggleClientGroupsEmptyState = function(ws_id, memberCount, observerCount) {
    var $memberColumn = $('#member-groups-' + ws_id);
    if (!$memberColumn.length) { return; }

    var $card = $memberColumn.closest('.client-access-card--groups');
    if (!$card.length) { return; }

    var $clientGroupsGrid = $card.find('.client-groups-grid');
    var $groupsEmptyState = $card.find('.groups-empty-state');
    var $clientAccessCardAction = $card.find('.client-access-card__action');

    var showEmptyState = memberCount === 0 && observerCount === 0;
    $clientGroupsGrid.toggleClass('hide', showEmptyState);
    $groupsEmptyState.toggleClass('hide', !showEmptyState);
    $clientAccessCardAction.toggleClass('hide', showEmptyState);
  };

  methods.toggleClientRolesEmptyState = function(ws_id, roleCount) {
    var $rolesBody = $('#workspace-roles-' + ws_id);
    if (!$rolesBody.length) { return; }

    var $card = $rolesBody.closest('.client-access-card--roles');
    if (!$card.length) { return; }

    var $clientRolesTable = $card.find('.client-roles-table');
    var $rolesEmptyState = $card.find('.roles-empty-state');
    var $clientAccessCardAction = $card.find('.client-access-card__action');

    var showEmptyState = roleCount === 0;
    $clientRolesTable.toggleClass('hide', showEmptyState);
    $rolesEmptyState.toggleClass('hide', !showEmptyState);
    var hideEditAction = showEmptyState && !is_same_agent;
    $clientAccessCardAction.toggleClass('hide', hideEditAction);
  };

  // here workspaceFilters.cachedWorkspaces is set from show.erb page
  methods.setWorkspaceLogo = function(item){
    if(item && item.workspace.display_id !== 1){
      var cachedData = workspaceFilters.cachedWorkspaces[item.workspace.display_id];
      if(cachedData){
        item.workspace['logo_id'] = cachedData.logo_id;
        item.workspace['workspace_logo'] = cachedData.workspace_logo;
      }
    }
  }

  methods.validateSoleGroupLeaders = function(agent_id, workspace_id){
    var workspace_sole_leader_groups = [];
    var url = API_V2_PATH + "/agents/" + agent_id + "/get_user_roles_with_scope_of_workspace";
    
    if (!hide_workspace_info) {
      url += "?workspace_id=" + workspace_id;
    }
    
    privateApiAjax({
      url: url,
      async: false,
      success: function (res) {
        workspace_sole_leader_groups = res.current_workspace_sole_leader_groups ? res.current_workspace_sole_leader_groups : [];
      },
      error: function (res) {
        toastr.error(I18n.t("js_translations.common.something_went_wrong"));
      }
    });
    return workspace_sole_leader_groups;
  };

  /**
   * Renders client-specific roles for a workspace with their associated permissions and groups.
   * 
   * This method processes role data and renders each role row with:
   * - Role name and scope information
   * - Associated workspaces (with tooltips for multiple workspaces)
   * - Associated groups (for scope 2 - specified groups)
   * - Elevated/blocked permissions banner (if applicable)
   * 
   * @param {Object} res - Response object containing roles_and_scope array and meta.workspaces
   */
  methods.renderClientSpecificRoles = function(res) {
    var GLOBAL_WORKSPACE_ID = WorkspaceStrategiesUtils.GLOBAL_WORKSPACE_ID;
    var roles = res.roles_and_scope || res.roles_info || [];
    var groups_data = groups_name_map;
    var show = [];
    var elevated_permission_res = {};
    elevated_permissions[GLOBAL_WORKSPACE_ID] = [];
    elevated_permission_res = methods.getElevatedPermissionsRequest();
    
    // Clear existing roles before re-rendering to avoid duplicates
    $('#workspace-roles-' + GLOBAL_WORKSPACE_ID).empty();
    
    var workspaces_map = {};
    if (res.meta && res.meta.workspaces) {
      res.meta.workspaces.forEach(function(ws) {
        workspaces_map[ws.id] = ws;
      });
    }

    var buildTooltip = function(items, getName) {
      if (items.length <= 1) return '';
      return items.slice(1).map(function(item) {
        return ItilUtil.sanitizeHTML(getName(item));
      }).join('<br>');
    };

    var getRoleWorkspaces = function(role) {
      var is_global = role.workspace_ids && role.workspace_ids.indexOf(GLOBAL_WORKSPACE_ID) !== -1;
      if (is_global || !role.workspace_ids || !role.workspace_ids.length) {
        return { workspaces: [], is_global: is_global };
      }
      
      var workspaces = role.workspace_ids
        .map(function(ws_id) { return workspaces_map[ws_id]; })
        .filter(Boolean);
      
      return { workspaces: workspaces, is_global: false };
    };

    var getGroupNames = function(role) {
      if (role.scope !== 2 || !role.group_id || !role.group_id.length) {
        return [];
      }
      return role.group_id
        .map(function(group_id) { return groups_data[group_id]; })
        .filter(Boolean);
    };

    var $workspaceRoles = $('#workspace-roles-' + GLOBAL_WORKSPACE_ID);
    
    roles.forEach(function(role) {
      var workspaceInfo = getRoleWorkspaces(role);
      var role_workspaces = workspaceInfo.workspaces;
      var is_global_workspace = workspaceInfo.is_global;
      
      // Get group data
      var group_names = getGroupNames(role);
      
      // Check for elevated/blocked permissions
      var elevatedPermission = _.find(
        elevated_permission_res[GLOBAL_WORKSPACE_ID], 
        function(obj) { return obj.role_id == role.role_id; }
      );
      if (elevatedPermission) {
        methods.getElevatedBlockedPermissions(elevatedPermission, GLOBAL_WORKSPACE_ID);
        show.push(methods.displayElevatedRolesPermissions(GLOBAL_WORKSPACE_ID, role.role_id));
      }
      
      // Build role data object
      var roleData = {
        role_id: role.role_id,
        role_name: role.role_name,
        scope: role.scope,
        scope_label: USER_ROLES_SCOPES[role.scope],
        workspaces: role_workspaces,
        workspaces_tooltip: buildTooltip(role_workspaces, function(ws) { return ws.name; }),
        is_global_workspace: is_global_workspace,
        group_id: role.group_id || [],
        group_names: group_names,
        groups_tooltip: buildTooltip(group_names, function(name) { return name; }),
      };

      // Render the role row
      var roleHtml = HBSUtils.getPartials('agents')['_client_specific_roles']({
        role: roleData
      });
      
      $workspaceRoles.append(roleHtml);
    });

    var hasElevatedPermissions = show.some(function(hasPermission) { return hasPermission; });
    $('#elvated-permissions-banner_' + GLOBAL_WORKSPACE_ID).toggleClass('hide', !hasElevatedPermissions);

    var rolesCount = roles ? roles.length : 0;
    methods.toggleClientRolesEmptyState(GLOBAL_WORKSPACE_ID, rolesCount);
  };

  return methods;
})(jQuery);
