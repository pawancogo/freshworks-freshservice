# frozen_string_literal: true
module Itam
  module AuthGateway
    module Device42Core
      module IamAuth
        class Authenticator < ::Channel::Iam::BaseAuthenticator
          class << self
            def path_feature_mapping
              @path_feature_mapping ||= {
                'default' => %i[]
              }.freeze
            end
          end

          def build_headers
            super.tap do |hsh|
              hsh['http_user_agent'] = Thread.current[:http_user_agent].to_s
            end
          end

          def build_iam_jwt
            JWT.encode(payload, AuthHelper.get_iam_service_secret(:itam_service))
          end

          private

          def payload
            {
              iss: 'fs-iam-service',
              iat: Time.now.to_i,
              exp: (Time.now.to_i + token_expiry_time),
              user_id: current_user.id.to_s,
              user_name: current_user.name,
              account_id: current_account.id.to_s,
              account_domain: current_account.full_domain,
              user_type: current_user.agent? ? 'Agent' : 'Requester',
              privileges: construct_privileges(current_user),
              department_ids: current_user.agent? ? [] : current_user.department_ids,
              legacy_msp: current_account.msp_enabled?,
              tz: current_user.time_zone.presence || current_account.time_zone.presence || Time.zone.name,
              locale: current_user.language.presence || current_account.language.presence || I18n.default_locale.to_s,
              tf: current_user.time_format.presence || current_account.time_format.presence || FsTimeFormat::TIME_FORMATS[:default]
            }
          end

          def construct_privileges(user)
            Itam::AuthGateway::Device42Core::Privileges.for(user)
          end

          def token_expiry_time
            @token_expiry_time ||= 15.minutes.to_i
          end
        end
      end
    end
  end
end
