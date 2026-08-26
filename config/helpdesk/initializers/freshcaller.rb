Freshcaller.configure do |config|
  config.signup_domain = FreshcallerConfig['signup_domain']
  config.signing_key = FreshcallerConfig['signing_key']
  config.verification_keys = FreshcallerConfig['verification_keys']
  config.app_name = AppConfig[:app_name]
  config.region = FreshcallerConfig['region']
  config.jwt_default_expiry = FreshcallerConfig['jwt_default_expiry']
  # config.domain_prefix = FreshcallerConfig['domain_prefix']
end

class Freshcaller::Account

    # overriding other_signup_params defined in freshcaller gem
    def other_signup_params
        acc_metric = Account.current.conversion_metric 
         {
          time_zone: acc_metric ? acc_metric.session_json.dig(:time, :tz_offset) : nil,
          currency: Account.current.currency_name,
          source: AppConfig[:app_name].downcase,
          country: acc_metric ? acc_metric.country : nil,
          first_referrer: acc_metric ? acc_metric.first_referrer : nil,
          session_json: acc_metric ? acc_metric.session_json : nil,
          first_landing_url: acc_metric ? acc_metric.first_landing_url : nil,
          fresh_id_version: 'V2'
        }
    end

end