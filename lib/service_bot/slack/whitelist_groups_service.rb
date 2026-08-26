# frozen_string_literal: true

module ServiceBot
  module Slack
    class WhitelistGroupsService
      def initialize(params:)
        @params = params
        @workspace_id = @params[:workspace_id]
        @collected_group_ids = (existing_groups_ids || []) + (newly_added_group_ids || [])
      end

      def call
        return true if @params.dig(:configs, :whitelisted_groups).nil?
        delete_whitelist_groups.success? && create_whitelist_groups.success?
      end

      private

      def delete_whitelist_groups
        @_delete_whitelist_groups ||= ServiceBot::Slack::DeleteWhitelistGroupsService.new(params: { group_ids: @collected_group_ids, workspace_id: @workspace_id})
      end

      def create_whitelist_groups
        @_create_whitelist_groups ||= ServiceBot::Slack::CreateWhitelistGroupsService.new(params: { group_ids: @collected_group_ids, workspace_id: @workspace_id})
      end

      def existing_groups_ids
        (@params.dig(:configs, :whitelisted_groups) || []).map { |group| group[:id] }.compact
      end

      def to_be_added_channels
        @to_be_added_channels ||= (@params.dig(:configs, :whitelisted_groups) || []).map { |group| group[:channel_id] }.compact
      end

      def newly_added_group_ids
        return if to_be_added_channels.blank?
        to_be_added_channels.each_with_object([]) do |channel_id, output|
          id = ServiceBot::Slack::Collaboration::AddBotToChannel.new(tool: 'slack', parent_group_id: channel_id, workspace_id: @workspace_id).id
          output.push(id)
        end
      end
    end
  end
end
