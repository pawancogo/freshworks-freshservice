# frozen_string_literal: true
class Workspace
  module PermissibleQuery
    class TasksSearch < Workspace::PermissibleQuery::Base
      SCOPES_MAPPING_BY_TASKABLE_TYPE = {
        "Helpdesk::Ticket": :ticket_scopes,
        "Itil::Problem": :problem_scopes,
        "Itil::Change": :change_scopes,
        "Itil::Release": :release_scopes
      }

      def initialize(user)
        super(user, :task, '')
      end

      def self.build(user)
        new(user).build
      end

      def build
        initialize_query

        accessible_modules = permissible_modules

        scopes = fetch_workspace_scopes
        accessible_group_ids = user.agent_group_ids

        add_owner_condition
        add_group_condition(accessible_group_ids)
        add_taskable_conditions(accessible_modules, scopes)

        returnable_query
      end

      private

      attr_reader :user

      def initialize_query
        @query = nil
      end

      def accumulate_query(cond)
        @query ? @query.f_or(cond) : (@query = cond)
      end

      def returnable_query
        @query || Search::Fql.create_from_query('')
      end

      def permissible_modules
        accessible_modules = []
        accessible_modules << :"Helpdesk::Ticket" if partial_access_to_modules?(:manage_tickets)
        return accessible_modules unless Account.current.features_included?(:itil_modules)
        CommonConstants::ITIL_MODULES.each do |key|
          module_class = :"Itil::#{key.to_s.camelize}"
          accessible_modules << module_class if partial_access_to_modules?(:"view_#{key}s")
        end

        accessible_modules
      end

      def partial_access_to_modules?(priv)
        user.user_workspaces(priv).present?
      end

      def fetch_workspace_scopes
        {
          ticket_scopes:   user.privileged_workspaces_groups_by_scope(:ticket, :manage_tickets),
          problem_scopes:  user.privileged_workspaces_groups_by_scope(:problem, :view_problems),
          change_scopes:   user.privileged_workspaces_groups_by_scope(:change, :view_changes),
          release_scopes:  user.privileged_workspaces_groups_by_scope(:release, :view_releases)
        }
      end

      def add_owner_condition
        owner_condition = owner_fql
        accumulate_query(owner_condition)
      end

      def add_group_condition(accessible_group_ids)
        return if accessible_group_ids.blank?
        group_condition = group_fql('group_id', accessible_group_ids)
        accumulate_query(group_condition)
      end

      def add_taskable_conditions(accessible_modules, scopes)
        accessible_modules.each do |taskable_class|
          taskable_condition = build_taskable_condition(taskable_class, scopes[SCOPES_MAPPING_BY_TASKABLE_TYPE[taskable_class]])
          accumulate_query(taskable_condition) if taskable_condition
        end
      end

      def add_workspace_condition(accessible_modules, scopes)
        accessible_modules.each do |taskable_class|
          scope = scopes[SCOPES_MAPPING_BY_TASKABLE_TYPE[taskable_class]]
          ws_ids = scope.dig(:all, :ws)
          next if ws_ids.blank?
          base_fql = Search::Fql.new('taskable_type', quote_taskable_type(taskable_class.to_s))
          ws_fql_string = base_fql.f_and(ws_fql(ws_ids))
          accumulate_query(ws_fql_string.parenthesize)
        end
      end

      def secret_groups_apply_for_tickets?(ticket_scope)
        Account.current.secret_groups_enabled? &&
          ticket_scope.dig(:all) &&
          user.unaccessible_group_ids_to_user.present?
      end

      def build_ticket_secret_group_condition(ws_fql_string, ticket_scope, key)
        return unless secret_groups_apply_for_tickets?(ticket_scope)
        group_ids = calculate_accessible_group_ids
        ws_fql_string.f_and(group_fql(key, group_ids))
      end

      def ws_fql(ws_ids)
        Search::Fql::GenericQuery.new(
          key: 'workspace_id',
          values: ws_ids,
          all_ids: Account.current.workspaces_from_cache.map(&:display_id)
        ).build_condition
      end

      def calculate_accessible_group_ids
        unaccessible_group_ids = user.unaccessible_group_ids_to_user
        all_group_ids = Account.current.groups_from_cache.map(&:id)

        # Use IN with accessible groups instead of NOT IN with unaccessible
        (all_group_ids - unaccessible_group_ids).insert(0, 0)
      end

      def owner_fql
        Search::Fql.new('owner_id', user.id).parenthesize
      end

      def group_fql(key, gp_ids)
        gp_ids = gp_ids.reject { |element| element == 0 }
        gq = Search::Fql::GroupQuery.new(key: key, values: gp_ids).build_condition
        Search::Fql.create_from_query(gq).parenthesize
      end

      def quote_taskable_type(taskable_type)
        taskable_type.include?('::') ? "'#{taskable_type}'" : taskable_type
      end

      def build_taskable_condition(taskable_class, scope)
        base_fql = Search::Fql.new('taskable_type', quote_taskable_type(taskable_class.to_s))
        conditions = []

        if (ws_ids = scope.dig(:all, :ws)).present?
          ws_fql_string = Search::Fql.new('parent_workspace_id', ws_ids)
          build_ticket_secret_group_condition(ws_fql_string, scope, 'parent_group_id') if taskable_class.eql?(:"Helpdesk::Ticket")
          conditions << ws_fql_string
        end

        if (group_ws_ids = scope.dig(:group, :ws)).present?
          group_ids = scope.dig(:group, :gp)
          grp_fql = group_fql('parent_group_id', group_ids)
          ws_fql_string = Search::Fql.new('parent_workspace_id', group_ws_ids)
          conditions << grp_fql.f_and(ws_fql_string).parenthesize
        end

        if (assigned_ws_ids = scope.dig(:assigned, :ws)).present?
          assigned_fql = Search::Fql.new('parent_owner_id', user.id)
          ws_fql_string = Search::Fql.new('parent_workspace_id', assigned_ws_ids)
          conditions << ws_fql_string.f_and(assigned_fql).parenthesize
        end

        result = conditions.one? ? base_fql.f_and(conditions.first) : base_fql.f_and(conditions.reduce { |q, cond| q.f_or(cond) }.parenthesize)
        result.parenthesize
      end
    end
  end
end
