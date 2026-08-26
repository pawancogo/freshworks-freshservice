# frozen_string_literal: true
# This class is used for hodor bot data migration, it builds a map of all channels where bot is installed for the account

module ServiceBot
  module Msteams
    class CollabGroupChannelsMapper
      def call
        # Fetch all Teams of an account
        collab_group_parents.each_with_object({}) do |group_parent, output|
          collab_channels_of_group_parent(group_parent[:group_parent_id]).each do |channel|
            output[channel[:realm_channel_id]] = channel.merge(group_parent_id: group_parent[:group_parent_id], realm_team_name: group_parent[:realm_team_name])
          end
        end
      end

      private

      def collab_group_parents
        ServiceBot::Actions::GroupParents.new({ act_as: 'bot' }).fetch
      end

      def collab_channels_of_group_parent(group_parent_id)
        ServiceBot::Actions::MsteamsGroups.new({ group_parent_id: group_parent_id, act_as: 'bot' }).fetch
      end
    end
  end
end
