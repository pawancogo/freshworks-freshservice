# frozen_string_literal: true
# This module is responsible for generating JWT tokens for
# Device42 API authentication.
# It uses the JWT gem to create a token with specific
# claims and a secret key.
# The generated token is used for authenticating requests to
# the Device42 API.
# The module includes methods to generate the JWT, set the issuer,
# and construct privileges based on the current user.
# It also handles token expiry time and user information retrieval.
module Itam
  module AuthGateway
    module Device42Core
      module JwtHelper
        extend self

        def generate_jwt(issuer: AppConfig['app_name'].downcase, secret:)
          payload = {
            iss: issuer,
            iat: Time.now.to_i,
            exp: (Time.now.to_i + token_expiry_time),
            privileges: construct_device42_privilege(current_user),
            user_id: current_user.id.to_s,
            account_id: Account.current.id.to_s,
            account_domain: Account.current.full_domain,
            user_name:  current_user.name.to_s,
            user_type: user_type,
            department_ids: current_user.agent? ? [] : current_user.department_ids,
            legacy_msp: Account.current.msp_enabled?,
            tz: current_user.time_zone.presence || Account.current.time_zone.presence || Time.zone.name,
            locale: current_user.language.presence || Account.current.language.presence || I18n.default_locale.to_s,
            tf: current_user.time_format.presence || Account.current.time_format.presence || FsTimeFormat::TIME_FORMATS[:default]
          }
          JWT.encode(payload, secret)
        end

        private

        def current_user
          # For ITAM, Current User is not set for Search Worker, hence using System User
          User.current || Account.current.system_user_from_cache
        end

        def token_expiry_time
          @token_expiry_time ||= 15.minutes.to_i
        end

        def construct_device42_privilege(user)
          Privileges.for(user)
        end

        def user_type
          if current_user.system_user?
            'System'
          elsif current_user.agent?
            'Agent'
          else
            'Requester'
          end
        end
      end
    end
  end
end
