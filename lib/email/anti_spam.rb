# frozen_string_literal: true

module Email::AntiSpam
  class << self
    def scan signup_params,account_id,account_name,account_domain
      Email::Antispam::EmailServiceEmailVerifier.scan(signup_params,account_id,account_name,account_domain) 
    end

    # This method is not ready for consumption at our end yet. It is to be used only for spam score retention at AntiSpam platform’s end.
    def template_contains_spam?(subject, message, notification_id)
      newrelic_begin_rescue {
        content = CGI.unescapeHTML(build_content(subject, message))
        response = SpamDetectionService::Service.new(
          Account.current.id.to_s, content,
          EMAIL_SERVICE_CONFIG[:application_id].to_s
        ).check_template_score
        response.spam?
      }
    end

    private

    def build_content(subject, message)
      "X-CREATED-TIME:#{Account.current.created_at.strftime("%m/%d/%Y")}\nX-ACCOUNT-TYPE:#{Account.current.subscription_from_cache.state}\nX-MRR:#{Account.current.subscription_from_cache.cmrr}\nSubject: #{subject}\nMessage: \n#{message}"
    end

  end
end
