# frozen_string_literal: true
module Agents
  module PermissionMethods
    SCOPE_TEXT_MAPPING = [
      [:all, :gl, 'agent.global'],
      [:group, :all_g, 'agent.group'],
      [:spec_group, :spec_g, 'agent.spec_group'],
      [:assigned, :res, 'agent.individual']
    ]

    SCOPE_TEXT = Hash[SCOPE_TEXT_MAPPING.map { |i| [i[0], i[2]] }]
    SCOPE_VAL_MAP = Hash[SCOPE_TEXT_MAPPING.map { |i| [i[1], i[0]] }]
    SCOPE_SUPPORTED_MODULES = %i(po_alerts_software csat cmdb_services alert_logs itam_modules journey_request_activity).freeze

    # ITAM modules that inherit scope from Assets module when Device42 is enabled
    ITAM_MODULES = [:device, :os, :software_component, :resource].freeze

    def acl_view_privilege_scopes
      user_scopes = {}
      usr = is_a?(Agent) ? user : self
      CommonConstants::ALL_SCOPE_MODULES.each do |mod|
        res_scope = User::TOKEN_MAPPING_BY_KEY.keys.detect { |scope| usr.has_access?(usr.privileges_adv[scope], get_view_privilege_name(mod)) }
        mod_scope = AgentsHelper::SCOPE_VAL_MAP[res_scope]
        user_scopes[mod] = Helpdesk::Roles::PERMISSION_KEYS_BY_TOKEN["#{mod_scope}_#{mod}s".to_sym] if mod_scope
      end
      user_scopes.values.map { |s| 2**s }.inject(0, :|)
    end

    def matching_scopes
      matching_scope = get_matching_scope(scopes)
      return matching_scope.transform_values { nil }
    end

    def matching_scopes_adv(modules: default_modules)
      # Sending nil for the modules for which the agent doesn't have scope at all
      # ticket: { scope: nil, groups: nil }
      modules.each_with_object({}) do |scope_module, adv_scopes|
        add_scope_details(scope_module, adv_scopes) if CommonConstants::ALL_SCOPE_MODULES.include?(scope_module)
        add_scopes_for_module(scope_module, adv_scopes) if is_a?(WorkspacePrivilege)
      end
    end

    def default_modules
      CommonConstants::ALL_SCOPE_MODULES + SCOPE_SUPPORTED_MODULES
    end

    def add_scope_details(scope_module, adv_scopes)
      scope_val = find_scope(scope_module)
      adv_scopes[scope_module] = {
        scope: scope_val.present? ? I18n.t(SCOPE_TEXT[scope_val], locale: :en) : nil,
        groups: (scope_val == :spec_group) ? user.privileged_groups(CommonConstants::VIEW_PRIVILEGE_MAPPING[scope_module], privileges_adv, workspace_id) : nil
      }
    end

    def add_scopes_for_module(scope_module, adv_scopes)
      case scope_module
      when :po_alerts_software
        add_unscoped_module(adv_scopes)
      when :csat
        add_csat_module(adv_scopes)
      when :cmdb_services
        add_service_module(adv_scopes)
      when :alert_logs
        add_alert_log_module(adv_scopes)
      when :itam_modules
        add_itam_modules(adv_scopes) if Account.current.itam_powered_from_device42?
      when :journey_request_activity
        add_journey_request_activity_module(adv_scopes)
      end
    end

    def add_unscoped_module(adv_scopes)
      global_scope = I18n.t(SCOPE_TEXT[:all], locale: :en)
      CommonConstants::WORKSPACE_SCOPE_PRIVILEGE_MAPPING.each do |module_name, view_privilege|
        scope = abilities.include?(view_privilege) ? global_scope : nil
        adv_scopes.merge!({ module_name => { scope: scope } })
      end
    end

    def add_csat_module(adv_scopes)
      scope_val = find_scope(:ticket)
      view_priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:ticket]
      adv_scopes[:csat] = { scope: scope_val.present? ? I18n.t(SCOPE_TEXT[scope_val], locale: :en) : nil,
                                     groups: (scope_val == :spec_group) ? user.privileged_groups(view_priv, privileges_adv, workspace_id) : nil }
    end

    def add_service_module(adv_scopes)
      scope_val = find_scope(:asset)
      view_priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:asset]
      adv_scopes[:cmdb_services] = { scope: scope_val.present? ? I18n.t(SCOPE_TEXT[scope_val], locale: :en) : nil,
                            groups: (scope_val == :spec_group) ? user.privileged_groups(view_priv, privileges_adv, workspace_id) : nil }
    end

    def add_alert_log_module(adv_scopes)
      global_scope = I18n.t(SCOPE_TEXT[:all], locale: :en)
      adv_scopes[:alert_logs] = { scope: abilities.include?(:view_alerts) ? global_scope : nil }
    end

    def add_journey_request_activity_module(adv_scopes)
      # Add journey_request_activity with same scope as journey_request
      adv_scopes[:journey_request_activity] = adv_scopes[:journey_request] if adv_scopes[:journey_request].present?
    end

    def find_ticket_scope
      return Helpdesk::Roles::PERMISSION_TOKENS_BY_KEY[0] if all_tickets_permission
      return Helpdesk::Roles::PERMISSION_TOKENS_BY_KEY[1] if group_tickets_permission
      return Helpdesk::Roles::PERMISSION_TOKENS_BY_KEY[2] if assigned_tickets_permission
    end

    def find_scope(mod, permissible_scope = false, priv = nil)
      # When accessed just with find_scope(mod), this method would return exact scopes (:all, :group, :spec_group, :assigned)
      # When accessed with find_scope(mod, true), this method would return permissible scopes (:all, :group, :assigned)
      # When accessed with find_scope(mod, false, :edit_problems), this method would return exact scopes for given privilege (:all, :group, :spec_group, :assigned)
      # When accessed with find_scope(mod, true, :edit_problems), this method would return permissible scopes for given privilege (:all, :group, :assigned)
      res_scope = find_exact_scope(mod.to_sym, priv)
      return res_scope unless permissible_scope
      (res_scope == :spec_group) ? :group : res_scope
    end

    CommonConstants::ALL_SCOPE_MODULES.each do |mod|
      define_method("all_#{mod}s_permission") do |privilege = get_view_privilege_name(mod)|
        check_scope_adv?(:all, mod, privilege)
      end
      define_method("group_#{mod}s_permission") do |privilege = get_view_privilege_name(mod)|
        check_scope_adv?(:group, mod, privilege)
      end
      define_method("assigned_#{mod}s_permission") do |privilege = get_view_privilege_name(mod)|
        check_scope_adv?(:assigned, mod, privilege)
      end
    end

    CommonConstants::ITIL_MODULES.each do |mod|
      define_method("can_view_all_#{mod}s?") do
        priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[mod.to_sym]
        return false if (validatable_workspaces.pluck(:display_id) - user.user_workspaces(priv).map(&:display_id)).present?
        return false if workspace_privileges.exclude_archived_ws.non_global.any? { |workspace_privilege| !can_view_all_workspace_modules?(workspace_privilege, mod) }
        true
      end
    end

    def all_solutions_permission(priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution])
      return false if (account.workspaces.visible.pluck(:display_id) - user.user_workspaces(priv).map(&:display_id)).present?
      return false if Account.current.workspaces_from_cache.map(&:display_id).to_set != Workspace.fetch_accessible_workspace_ids(true).to_set
      return false if is_a?(Agent) && workspace_privileges.non_global.any? { |workspace_privilege| !workspace_privilege.all_solutions_permission }
      return check_scope_adv?(:all, :solution, priv) unless is_a?(Agent)
      true
    end

    def all_solutions_in_atleast_one_workspace(priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution])
      workspace_privileges.non_global.any? { |workspace_privilege| workspace_privilege.all_solutions_in_atleast_one_workspace }
    end

    def group_solutions_permission(priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution])
      workspace_privileges.non_global.any? { |workspace_privilege| workspace_privilege.group_solutions_permission }
    end

    def assigned_solutions_permission(priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution])
      workspace_privileges.non_global.any? { |workspace_privilege| workspace_privilege.assigned_solutions_permission }
    end

    def all_module_permission
      if is_a?(Agent)
        user.can_view_all_tickets? && can_view_all_problems? && can_view_all_changes? && can_view_all_releases?
      else
        (all_tickets_permission && all_problems_permission && all_changes_permission &&
          all_releases_permission)
      end
    end

    def check_scope_adv?(scope, mod, privilege)
      res_scope = find_scope(mod, true, privilege)
      scope == res_scope
    end

    def get_view_privilege_name(mod)
      # This constant has to be changed if any of :manage_tickets, :view_problems, :view_changes, :view_releases
      # :view_ci, :view_contracts, :view_solutions are renamed.
      CommonConstants::VIEW_PRIVILEGE_MAPPING[mod.to_sym]
    end

    # we use scopes of the agent to get the scope for view_priv of a module, if scope is needed for other privileges, privileges_adv is used to get the scope.
    def find_exact_scope(mod, priv)
      priv ||= get_view_privilege_name(mod)
      if priv == get_view_privilege_name(mod)
        # Bitwise AND of scopes with combined scope map of the module will give powered scope value of the module
        # If scopes is 152137 (Global scope in all scoped modules)
        # 152137 & 2097159 (for ticket 0, 1, 2, 21 are possible scope values and 2**0 | 2**1 | 2**2 | 2**21 = 2097159)
        # Results in 1 (2**0). We have to deduce the 0 from 1 by solving for eqn 2**x = 1, using log base 2
        # Math.log with base 2 gives you actual scope value (0 in this case)
        powered_scope = scopes & Helpdesk::Roles::MODULE_SCOPE_MASK_MAP[mod]
        scope_val = (powered_scope == 0) ? nil : Math.log(powered_scope, 2).to_i # Converting to to_i as log returns float
        Helpdesk::Roles::PERMISSION_TOKENS_BY_SCOPE[scope_val]
      else
        usr = is_a?(Agent) ? user : self
        res_scope = User::TOKEN_MAPPING_BY_KEY.keys.detect { |scope| usr.has_access?(usr.privileges_adv[scope], priv) }
        AgentsHelper::SCOPE_VAL_MAP[res_scope]
      end
    end

    # ESM: cleanup
    # combine with existing scope methods
    def get_combined_scope
      return unless is_a?(Agent)
      combined_scopes = workspace_privileges.map(&:scopes).inject(0, :|)
      matching_scopes = acc_matching_scopes(account, combined_scopes)
      matching_scopes.update(matching_scopes) { |_scope_module, scope_permission| Helpdesk::Roles::PERMISSION_TOKENS_BY_KEY[scope_permission] }
    end

    def get_user_scope
      acc_matching_scopes(account, scopes)
    end

    def get_scope
      agent_scopes = get_user_scope
      agent_scopes.update(agent_scopes) { |_scope_module, scope_permission| Helpdesk::Roles::PERMISSION_TOKENS_BY_KEY[scope_permission] }
    end

    def get_matching_scope(merged_scopes)
      scopes = Helpdesk::Roles::PERMISSION_TOKENS_BY_KEY.keys.select { |i| p = 2**i; (merged_scopes & p) == p }
      matching_scope = {}
      scopes.each do |scope|
        module_name = Helpdesk::Roles::MODULE_SCOPE_MAP.select { |_k, v| v.include? scope }.keys[0]
        matching_scope[module_name] = scope
      end
      matching_scope
    end

    def acc_matching_scopes(account, merged_scopes)
      user_scopes = get_matching_scope(merged_scopes)
      user_scopes = user_scopes.except(:asset) unless account.ham_enabled?
      user_scopes = user_scopes.except(:contract) unless account.features_included?(:contract)
      user_scopes = user_scopes.except(:problem, :change, :release) unless account.features_included?(:itil_modules)
      user_scopes
    end

    private

    def validatable_workspaces
      Workspace.fetch_non_business_workspaces(account.workspaces.visible)
    end

    def can_view_all_workspace_modules?(workspace_priv, mod)
      if workspace_priv.workspace.business_workspace?
        workspace_priv.all_tickets_permission
      else
        workspace_priv.send("all_#{mod}s_permission")
      end
    end

    def add_itam_modules(adv_scopes)
      scope_val = find_scope(:asset)
      view_priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:asset]
      scope = { scope: scope_val.present? ? I18n.t(SCOPE_TEXT[scope_val], locale: :en) : nil,
        groups: (scope_val == :spec_group) ? user.privileged_groups(view_priv, privileges_adv, workspace_id) : nil }
      ITAM_MODULES.each do |module_name|
        adv_scopes[module_name] = scope
      end
    end
  end
end
