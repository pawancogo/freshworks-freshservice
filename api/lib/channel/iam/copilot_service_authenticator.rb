# frozen_string_literal: true

module Channel
  module Iam
    class CopilotServiceAuthenticator < BaseAuthenticator
      PATH_FEATURE_MAPPING = {
        'default' => []
      }.freeze

      COPILOT_PRIVILEGES_CONFIG = YAML.load_file(Rails.root.join('config/privileges.yml'))[:privileges].freeze

      class << self
        def path_feature_mapping
          PATH_FEATURE_MAPPING
        end
      end

      def guest_api?
        false
      end

      def public_api?
        false
      end

      def build_headers
        { 'x-fw-authorization' => "Bearer #{fetch_access_token}" }
      end

      private

      def fetch_access_token
        response = ::Freshworks::Auth.refresh_client_access_token(nil, request_body)
        raise "FreshID token error: #{response.error_message}" if response.try(:is_error)

        response.credentials&.access_token
      end

      def request_body
        {
          claims: {
            user_id:        current_user.id.to_s,
            user_email:     current_user.email,
            account_id:     current_account.id.to_s,
            product:        'freshservice',
            account_domain: current_account.full_domain,
            privileges:     construct_privilege_bitmask,
            username:       current_user.name,
            type:           current_user.agent? ? 'agent' : 'requester',
            agent_type_id:  current_user.agent? ? current_user.agent&.agent_type : nil,
            org_user_id:    current_user.freshid_authorization&.uid.to_s,
            org_id:         current_account.organisation&.id.to_s,
            auth_required:  true
          }
        }
      end

      def construct_privilege_bitmask
        COPILOT_PRIVILEGES_CONFIG.inject(0) do |sum, (privilege, bit_position)|
          current_user.privilege?(privilege, nil, options: {}) ? sum + (2**bit_position) : sum
        end.to_s
      end
    end
  end
end
