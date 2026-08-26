# frozen_string_literal: true
module ServiceBot
  class VaTestingChannelScopeNotifier < ServiceBot::VaTestingBaseNotifier
    def subject
      I18n.t("integrations.service_bot.va_testing.user_onboarding.channel_scope.subject", platform: platform_name, channel_name: channel_name)
    end

    def scope_name
      'channel_scope'
    end
  end
end
