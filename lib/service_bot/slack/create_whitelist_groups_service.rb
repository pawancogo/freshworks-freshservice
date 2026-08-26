# frozen_string_literal: true

module ServiceBot
  module Slack
    class CreateWhitelistGroupsService
      def initialize(params:)
        @workspace_id = params[:workspace_id]
        @existing_whitelist_groups = existing_whitelist_groups
        @new_whitelist_groups = params[:group_ids] || params.dig(:slack, :new_whitelist_groups)
      end

      def call
        @_call ||= begin
          result = add_whitelist_groups
          notify_channel if result&.success?
          result
        end
      end

      def success?
        no_change_needed? || call.success?
      end

      private

      def notify_channel
        ServiceBot::Slack::WhitelistNotificationService.new(group_ids: groups_to_add).notify
      end

      def no_change_needed?
        @no_change_needed ||= @new_whitelist_groups.blank? || groups_to_add.blank?
      end

      def add_whitelist_groups
        return if no_change_needed?
        ServiceBot::Actions::CreateWhitelistGroups.new({
            group_ids: groups_to_add,
            realm: 'slack',
            workspace_id: @workspace_id
          }).call
      end

      def groups_to_add
        @groups_to_add ||= @new_whitelist_groups - (@existing_whitelist_groups.presence || [])
      end

      def existing_whitelist_groups
        ServiceBot::Actions::WhitelistedGroups.new({channel_type: 'slack', workspace_id: @workspace_id}).group_ids
      end
    end
  end
end
