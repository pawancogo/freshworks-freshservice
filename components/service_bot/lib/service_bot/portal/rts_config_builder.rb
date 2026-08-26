# frozen_string_literal: true

module ServiceBot
  module Portal
    class RtsConfigBuilder
      def initialize(account:, user:)
        @account = account
        @user = user
      end

      def build
        return {} if bot.nil?

        {
          token: rts_token,
          accountId: bot.rts_account_id,
          url: ConvUiConfig['rts_url'],
          userId: rts_user_id,
          channelName: "fs_va_on_portal_#{@user&.id}_#{@account.id}_#{SecureRandom.uuid}"
        }
      end

      private

      def bot
        @bot ||= @account.chatbot_setting
      end

      def rts_token
        JWT.encode({ accId: bot.rts_account_id, userId: rts_user_id }, bot.rts_key)
      end

      def rts_user_id
        @user ? "va-on-portal-#{@user.id}" : SecureRandom.uuid
      end
    end
  end
end
