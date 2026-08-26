# frozen_string_literal: true

module Itil
  class Announcement
    class Audience
      class GroupedUsers
        def initialize(announcement:)
          @announcement = announcement
        end

        def call
          @announcement.everyone.where("users.id in (?) #{grouped_visibility_options_query}", grouped_user_ids)
        end

        private

        def grouped_visibility_options_query
          case @announcement.grouped_visibility_options
          when 'all_agents'
            'OR helpdesk_agent = true'
          when 'all_requesters'
            'OR helpdesk_agent = false'
          else
            ''
          end
        end

        def grouped_user_ids
          (agent_group_user_ids + requester_group_user_ids + department_user_ids + workspace_user_ids).uniq
        end

        def requester_group_user_ids
          return [] if requester_group_ids.blank?
          Itil::RequesterGroupMapping.where(group_id: requester_group_ids).pluck(:requester_id)
        end

        def requester_group_ids
          @announcement.requester_groups.ids
        end

        def department_user_ids
          return [] if department_ids.blank?
          Itil::DepartmentUser.where(department_id: department_ids).pluck(:user_id)
        end

        def department_ids
          @announcement.departments.ids
        end

        def agent_group_user_ids
          return [] if agent_groups_ids.blank?
          AgentGroup.where(group_id: agent_groups_ids).pluck(:user_id)
        end

        def agent_groups_ids
          @announcement.agent_groups.ids
        end

        def workspace_user_ids
          @announcement.visible_workspaces.includes(:workspace_users).flat_map do |workspace|
            workspace.workspace_users.pluck(:user_id)
          end
        end
      end
    end
  end
end
