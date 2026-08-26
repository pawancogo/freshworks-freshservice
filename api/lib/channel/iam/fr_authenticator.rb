# frozen_string_literal: true

module Channel
  module Iam
    class FrAuthenticator < BaseAuthenticator
      class << self
        def path_feature_mapping
          @path_feature_mapping ||= {
            'default' => %i[fr_project]
          }.freeze
        end
      end

      private

      def build_iam_jwt
        fr_api_secret = FRESHRELEASE_CONFIG[:api_secret]
        jwt = JWT.encode(payload, fr_api_secret)
        JWE.encrypt(jwt, fr_api_secret, alg: 'dir')
      end

      def payload
        fr_payload = super
        is_new_gen_enabled = current_account.new_gen_pm_enabled?
        fr_payload.tap { |hash| hash[:is_new_gen_enabled] = is_new_gen_enabled }
        return fr_payload unless is_new_gen_enabled

        user_abilities = current_user.abilities & Export::Project::Constants::NEW_GEN_PROJECT_ABILITIES
        fr_payload.tap do |hash|
          hash[:fr_domain] = fr_app_config[:domain]
          hash[:fr_account_id] = fr_app_config[:fr_account_id]
          hash[:user_abilities] = user_abilities
        end
      end

      def fr_app_config
        @fr_app_config ||= (current_account.fr_app&.configs&.dig(:inputs) || {})
      end
    end
  end
end
