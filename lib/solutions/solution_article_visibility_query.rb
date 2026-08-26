# frozen_string_literal: true

module Solutions
  class SolutionArticleVisibilityQuery
    def initialize(user, group_source = :agent_groups)
      @user = user
      @group_source = group_source
    end

    def build
      return nil if @user.can_view_all_solutions?

      visibility_parts = [base_visibility_query]
      add_group_visibility(visibility_parts)
      add_workspace_visibility(visibility_parts)

      "(#{visibility_parts.join(' OR ')})"
    end

    private

    def visibility_keys
      @visibility_keys ||= ::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN
    end

    def base_visibility_query
      base_ids = [
        visibility_keys[:anyone],
        visibility_keys[:logged_users],
        visibility_keys[:agents],
        visibility_keys[:departments],
        visibility_keys[:requester_groups]
      ]
      Search::Utils.build_freshquery({'folder_visibility': base_ids})
    end

    def add_group_visibility(visibility_parts)
      group_ids = fetch_group_ids
      return if group_ids.blank?

      all_group_ids = ::Account.current.groups_from_cache.map(&:id)
      return if all_group_ids.blank?

      group_query = build_group_visibility_query(group_ids, all_group_ids)
      visibility_parts << group_query if group_query.present?
    end

    def build_group_visibility_query(group_ids, all_group_ids)
      group_filter = Search::Fql::GenericQuery.new(
        key: 'group_folder_group_ids',
        values: group_ids,
        all_ids: all_group_ids
      ).build_condition
      return nil if group_filter.blank?

      group_filter = "(#{group_filter})" if group_filter.include?(' OR ')
      "(folder_visibility:#{visibility_keys[:groups]} AND #{group_filter})"
    end

    def add_workspace_visibility(visibility_parts)
      return unless @user.agent? && @user.workspace_ids.present?

      workspace_filter = Search::Utils.build_freshquery({'group_folder_workspace_ids': @user.workspace_ids})
      workspace_filter = "(#{workspace_filter})" if workspace_filter.include?(' OR ')
      visibility_parts << "(folder_visibility:#{visibility_keys[:workspaces]} AND #{workspace_filter})"
    end

    def fetch_group_ids
      case @group_source
      when :privileged_groups
        @user.privileged_groups(:view_solutions)
      when :agent_groups
        @user.agent_group_ids
      else
        raise ArgumentError, "Invalid group_source: #{@group_source}. Must be :privileged_groups or :agent_groups"
      end
    end
  end
end
