# frozen_string_literal: true
module ServiceBot
  module Slack
    class TestingUserManager
      SLACK = "slack"

      def initialize(channel_id, user_ids, workspace_id = nil)
        @channel_id = channel_id
        @user_ids = user_ids
        @workspace_id = workspace_id
      end

      def call
        return unless @channel_id.present? && @user_ids.present?
        ServiceBot::Collaboration::AddUsersChannel.new(params).call
      end

      private

      def params
        {
          tool: SLACK,
          agent_emails: user_emails,
          group_id: @channel_id,
          realm_workspace_id: @workspace_id
        }
      end

      def user_emails
        @user_emails ||= Account.current.users.where(id: @user_ids).pluck(:email)
      end
    end
  end
end
