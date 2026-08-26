# frozen_string_literal: true

module Citadel
  module Constants
    BASE_URL = "#{CITADEL_CONFIG[:base_url]}".freeze
    ALGORITHM = 'RS256'
    TOKEN_EXPIRY_TIME = 30.minutes
    JWT_KID = 'freshservice_authz1'
    ACCOUNT_ID = "#{CITADEL_CONFIG[:account_id]}".freeze
    SERVICE_NAME = 'freshservice'
    USER_ID = '1'
    TARGET_SHELL = 'default'.freeze
    PRODUCT = 'freshservice'.freeze
    ALERT_MANAGEMENT_HOST_US = "alerts.#{AppConfig['base_domain'][Rails.env]}".freeze
  end
end
