# frozen_string_literal: true

module ServiceBot
  module Msteams
    # Adds the configured testing-group users to a freshly created MS Teams
    # testing channel via freshconnect's add-members endpoint, so every tester
    # (not just the agent who triggered configuration) can interact with the
    # AI agent in that channel.
    class TestingUserManager
      MS_TEAMS = 'ms_teams'

      def initialize(channel_id, user_ids)
        @channel_id = channel_id
        @user_ids = Array(user_ids).compact
      end

      def call
        return if @channel_id.blank? || @user_ids.empty?

        ServiceBot::Collaboration::AddUsersChannel.new(
          tool: MS_TEAMS,
          group_id: @channel_id,
          agent_emails: user_emails
        ).call
      end

      private

      def user_emails
        Account.current.users.where(id: @user_ids).pluck(:email)
      end
    end
  end
end
