# frozen_string_literal: true

module Itil::PermissibleTasksConcern
  extend ActiveSupport::Concern

  include TicketFieldsValidation

  included do

    scope :permissible , lambda { |user|
      where(agent_permission(user))
    }

    def editable?(group_ids = User.current.agent_groups.pluck(:group_id))
      (taskable_privileges(User.current)[send(:taskable_type_mod).to_sym] && !invalid_responder?(self, User.current.id)) || (owner_id == User.current.id) || group_id.in?(group_ids)
    end

    private

    def self.agent_permission(user)
      fully_accessible_modules, partially_accessible_modules = permissible_modules(user)
      build_task_conditions(fully_accessible_modules, partially_accessible_modules, user)
    end

    def self.permissible_modules(user)
      fully_accessible_modules = []
      partially_accessible_modules = []

      if user.can_view_all_tickets?
        fully_accessible_modules << :"Helpdesk::Ticket"
      elsif partial_access_to_modules?(:manage_tickets, user)
        partially_accessible_modules << :"Helpdesk::Ticket"
      end

      fully_accessible_modules << :Project if Account.current.features_included?(:project) && User.current.privilege?(:view_projects)

      return [fully_accessible_modules, partially_accessible_modules] unless Account.current.features_included?(:itil_modules)

      CommonConstants::ITIL_MODULES.each do |key|
        module_class = :"Itil::#{key.to_s.camelize}"
        fully_accessible_modules << module_class and next if user.agent&.send(:"all_#{key}s_permission")
        partially_accessible_modules << module_class if partial_access_to_modules?(:"view_#{key}s", user)
      end

      [fully_accessible_modules, partially_accessible_modules]
    end

    def self.build_task_conditions(fully_accessible_modules, partially_accessible_modules, user)
      accessible_modules = fully_accessible_modules + partially_accessible_modules
      accessible_modules.delete(:Project)
      ticket_scopes = user.privileged_workspaces_groups_by_scope(:ticket, :manage_tickets)
      problem_scopes = user.privileged_workspaces_groups_by_scope(:problem, :view_problems)
      change_scopes = user.privileged_workspaces_groups_by_scope(:change, :view_changes)
      release_scopes = user.privileged_workspaces_groups_by_scope(:release, :view_releases)
      all_task_workspaces = []
      all_task_workspaces << ticket_scopes[:all][:ws] if ticket_scopes.dig(:all)&.dig(:ws)
      all_task_workspaces << problem_scopes[:all][:ws] if problem_scopes.dig(:all)&.dig(:ws)
      all_task_workspaces << change_scopes[:all][:ws] if change_scopes.dig(:all)&.dig(:ws)
      all_task_workspaces << release_scopes[:all][:ws] if release_scopes.dig(:all)&.dig(:ws)
      if Account.current.secret_groups_enabled? && ticket_scopes.dig(:all)
        unaccessible_group_ids = user.unaccessible_group_ids_to_user
        unaccessible_group_ids.insert(0, 0) if unaccessible_group_ids.blank?
        conditions = ["((taskable_type = \"Helpdesk::Ticket\" && group_id not in (?)) && workspace_id in (?) )", unaccessible_group_ids.flatten!&.uniq!, all_task_workspaces.flatten!&.uniq!]
      else
        conditions = ["workspace_id in (?)", all_task_workspaces.flatten!&.uniq!]
      end
      conditions[0] += " || owner_id = #{user.id}"
      accessible_group_ids = user.agent_group_ids
      conditions[0] += " || group_id in (#{accessible_group_ids.join(',')})" if accessible_group_ids.present?
      accessible_modules.each do |taskable_class|
        taskable_sql = get_permissible_parents_sql(taskable_class.to_s.demodulize.downcase, user)
        conditions[0] += " || (taskable_type = \"#{taskable_class}\" && taskable_id in (#{taskable_sql}) )"
      end
      conditions
    end

    def self.partial_access_to_modules?(priv, curr_user)
      curr_user.user_workspaces(priv).present?
    end

    def self.get_permissible_parents_sql(taskable_type, user)
      account_association = taskable_type.eql?('change') ? :itil_changes : taskable_type.pluralize.to_sym
      Account.current.send(account_association).permissible(user).select(:id).to_sql
    end

    def taskable_privileges(user)
      {
        ticket: esm_module_privilege?(:manage_ticket_tasks),
        problem: esm_module_privilege?(:manage_problem_tasks),
        change: esm_module_privilege?(:manage_change_tasks),
        release: esm_module_privilege?(:manage_release_tasks),
        project: (user.privilege?(:manage_own_projects) || user.privilege?(:manage_all_projects) || user.privilege?(:work_on_projects))
      }
    end

    def esm_module_privilege?(privilege_name)
      Task::Service::TaskParentService.parent_esm_privilege?(self, privilege_name)
    end
  end
end
