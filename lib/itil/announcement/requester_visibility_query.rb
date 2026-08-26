# frozen_string_literal: true

module Itil
  class Announcement
    class RequesterVisibilityQuery
      include Itil::Announcement::DepartmentsScope
      include Itil::Announcement::WorkspacesScope

      def initialize(user: User.current)
        @user = user
        @account = Account.current
      end

      def call
        everyone_or_requesters_only
          .or(grouped_visibility_options_is_all_requesters)
          .or(requester_group_scope)
          .or(departments_scope)
          .or(workspaces_scope)
          .select('distinct topics.*')
      end

      private

      def scoper
        @_scoper ||= @account.itil_announcements.left_outer_joins(:accessibles).distinct
      end

      def everyone_or_requesters_only
        scoper.where(
          visibility: [
            Itil::Announcement::VISIBILITY_BY_SYMBOL[:everyone],
            Itil::Announcement::VISIBILITY_BY_SYMBOL[:requesters_only]
          ]
        )
      end

      def grouped_visibility_options_is_all_requesters
        scoper.where(
          visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:grouped_visibility],
          grouped_visibility_options: Itil::Announcement.grouped_visibility_options[:all_requesters]
        )
      end

      def requester_group_scope
        return scoper.none if requester_group_ids.blank?
        scoper.where(
          item_access_mappings: {
            accessible_type: Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:requester_group],
            accessible_id: requester_group_ids
          }
        )
      end

      def requester_group_ids
        @_requester_group_ids ||= @user.requester_groups.pluck(:group_id)
      end
    end
  end
end
