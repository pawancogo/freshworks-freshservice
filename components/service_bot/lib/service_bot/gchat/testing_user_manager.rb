# frozen_string_literal: true

module ServiceBot
  module Gchat
    class TestingUserManager
      GCHAT = "gchat"

      def initialize(channel_id, user_ids)
        @channel_id = channel_id
        @user_ids = user_ids
      end

      def call
        return unless @channel_id.present? && @user_ids.present?
        ServiceBot::Collaboration::AddUsersChannel.new(params).call
      end

      private

      def params
        {
          tool: GCHAT,
          agent_emails: user_emails,
          group_id: @channel_id
        }
      end

      def user_emails
        @user_emails ||= Account.current.users.where(id: @user_ids).pluck(:email)
      end
    end
  end
end
