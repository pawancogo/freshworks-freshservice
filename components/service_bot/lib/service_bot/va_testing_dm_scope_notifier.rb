# frozen_string_literal: true
module ServiceBot
  class VaTestingDmScopeNotifier < ServiceBot::VaTestingBaseNotifier
    def subject
      I18n.t("integrations.service_bot.va_testing.user_onboarding.dm_scope.subject", platform: platform_name)
    end

    def scope_name
      'dm_scope'
    end
  end
end
