class MobileFooterUrlEmailNotifications

  IOS_APP_URL = 'https://apps.apple.com/app/freshservice/id891265220'
  ANDROID_APP_URL = 'https://play.google.com/store/apps/details?id=com.freshservice.helpdesk'

  class << self
    def construct_mobile_url(params, notification_type, agent = true, recipient: nil)
      mobile_footer = nil
      recipient_locale = recipient.language.to_sym if recipient.present?
      case notification_type
        when EmailNotification::NEW_TICKET
          key_name = agent ? 'agent' : 'requester'
          mobile_footer = I18n.t("mobile.placeholders.#{key_name}_new_ticket", ios_url: IOS_APP_URL, android_url: ANDROID_APP_URL, locale: recipient_locale)
        when EmailNotification::FIRST_RESPONSE_SLA_VIOLATION, EmailNotification::RESOLUTION_TIME_SLA_VIOLATION
          mobile_footer = I18n.t('mobile.placeholders.response_sla', ios_url: IOS_APP_URL, android_url: ANDROID_APP_URL, locale: recipient_locale)
      end

      params['mobile_url'] = mobile_footer if mobile_footer.present?
      params
    end
  end
end