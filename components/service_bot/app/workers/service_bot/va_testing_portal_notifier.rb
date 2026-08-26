# frozen_string_literal: true
module ServiceBot
  class VaTestingPortalNotifier < ServiceBot::VaTestingBaseNotifier
    def subject
      I18n.t('integrations.portal_template.subject')
    end

    def scope_name
      'support_portal'
    end
  end
end
