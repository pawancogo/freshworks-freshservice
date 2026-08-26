module ServiceBot
  module AuthorizationHelper
    include Itil::ServiceAuth

    config = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
    SERVICE_CONFIGS = config[:service_configs]

    VALID_ISSUERS = %w[ml ai-apps].freeze

    def authenticate
      auth = check_jwt_format(request.headers['Authorization'])
      jwt_valid = auth.present? && validate_service_token(auth)
      head(:unauthorized) unless jwt_valid
    end

    def check_jwt_format(token)
      token = token.split(' ')
      token[1] if token.size == 2 && token[1].split('.').size == 3
    end

    def validate_service_token(token)
      payload = JSON.parse(jwt_decode64(token.split('.')[1]))
      iss = payload['iss'].to_s.presence
      return false unless VALID_ISSUERS.include?(iss)

      service_secret = get_service_secret(iss)
      (service_secret.present? && JWT.decode(token, service_secret))
    rescue => e
      NewRelic::Agent.notice_error(e, { account_id: Account.current.id, message: "Error while authenticating - #{e.message}"})
      false
    end

    def get_service_secret(service_type)
      SERVICE_CONFIGS[service_type.to_sym]
    end

    def freddy_jwt_token
      JWT.encode({iss: AppConfig[:app_name].downcase, exp: Time.now.to_i + 20.minutes},
                 MlServiceConfig[:freddy_advice][:secret],
                 'HS256')
    end

    def generate_callback_jwt
      payload = {
          iss: :freshservice,
          exp: Time.now.to_i + 20.minutes
      }
      JWT.encode(payload, get_service_secret(:ml))
    end
  end
end
