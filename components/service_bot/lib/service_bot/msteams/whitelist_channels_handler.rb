# frozen_string_literal: true
module ServiceBot
  module Msteams
    class WhitelistChannelsHandler
      def initialize(params:)
        @params = params
      end

      def call
        delete_whitelist_groups
        create_whitelist_groups
      end

      private

      def existing_whitelist_groups_params
        @params.dig(:configs, :existing_whitelist_groups)
      end

      def new_whitelist_groups_params
        @params.dig(:configs, :new_whitelist_groups)
      end

      def delete_whitelist_groups
        return if existing_whitelist_groups_params.blank?
        groups_to_remove = existing_whitelist_groups_params - (new_whitelist_groups_params || [])
        return if groups_to_remove.empty?
        ServiceBot::Actions::DeleteWhitelistGroups.new({
          group_ids: groups_to_remove,
          realm: 'ms_teams', workspace_id: @params[:tenant_id] }.compact
        ).call
      end

      def create_whitelist_groups
        return if new_whitelist_groups_params.blank?
        groups_to_add = new_whitelist_groups_params - (existing_whitelist_groups_params || [])
        return if groups_to_add.empty?
        ServiceBot::Actions::CreateWhitelistGroups.new({
            group_ids: groups_to_add,
            realm: 'ms_teams', workspace_id: @params[:tenant_id]
          }.compact
        ).call
      end
    end
  end
end
