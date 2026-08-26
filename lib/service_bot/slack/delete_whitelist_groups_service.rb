# frozen_string_literal: true

module ServiceBot
  module Slack
    class DeleteWhitelistGroupsService
      def initialize(params:)
        @workspace_id = params[:workspace_id]
        @existing_whitelist_groups = existing_whitelist_groups
        @new_whitelist_groups = params[:group_ids] || params.dig(:slack, :new_whitelist_groups)
      end

      def call
        @_call ||= delete_whitelist_groups
      end

      def success?
        no_change_needed? || call.success?
      end
      private

      def no_change_needed?
        @existing_whitelist_groups.blank? || groups_to_remove.blank?
      end
      def delete_whitelist_groups
        return if no_change_needed?
        ServiceBot::Actions::DeleteWhitelistGroups.new({
            group_ids: groups_to_remove,
            realm: 'slack',
            workspace_id: @workspace_id
          }).call
      end

      def groups_to_remove
        @groups_to_remove ||= @existing_whitelist_groups - (@new_whitelist_groups.presence || [])
      end

      def existing_whitelist_groups
        ServiceBot::Actions::WhitelistedGroups.new({channel_type: 'slack', workspace_id: @workspace_id}).group_ids
      end
    end
  end
end
