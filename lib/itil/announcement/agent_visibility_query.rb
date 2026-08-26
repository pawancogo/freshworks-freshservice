# frozen_string_literal: true

module Itil
  class Announcement
    class AgentVisibilityQuery
      include Itil::Announcement::DepartmentsScope

      def initialize(user: User.current)
        @user = user
        @account = Account.current
      end

      def call
        return scoper if @user.is_admin?
        everyone_or_agents_only
          .or(grouped_visibility_options_is_all_agents)
          .or(agent_group_scope)
          .or(departments_scope)
          .select('distinct topics.*')
      end

      private

      def scoper
        @_scoper ||= @account.itil_announcements.left_outer_joins(:accessibles).distinct
      end

      def everyone_or_agents_only
        scoper.where(
          visibility: [
            Itil::Announcement::VISIBILITY_BY_SYMBOL[:everyone],
            Itil::Announcement::VISIBILITY_BY_SYMBOL[:agents_only]
          ]
        )
      end

      def grouped_visibility_options_is_all_agents
        scoper.where(
          visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:grouped_visibility],
          grouped_visibility_options: Itil::Announcement.grouped_visibility_options[:all_agents]
        )
      end

      def agent_group_scope
        return scoper.none if agent_group_ids.blank?
        scoper.where(
          item_access_mappings: {
            accessible_type: Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:agent_group],
            accessible_id: agent_group_ids
          }
        )
      end

      def agent_group_ids
        @_agent_group_ids ||= @user.agent_groups.pluck(:group_id)
      end
    end
  end
end
