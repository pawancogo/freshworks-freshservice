# frozen_string_literal: true

module Channel
  module Iam
    class TaskServiceAuthenticator < BaseAuthenticator
      PATH_FEATURE_MAPPING = {
        'default' => %i[]
      }.freeze

      TASK_PRIVILEGES = YAML.load_file(Rails.root.join('config/task_service_privileges.yml'))[:privileges].freeze

      def self.path_feature_mapping
        PATH_FEATURE_MAPPING
      end

      def build_headers
        super.tap do |hsh|
          hsh['http_user_agent'] = Thread.current[:http_user_agent].to_s
        end
      end

      private

      def payload
        super.merge!(
          type: current_user.get_user_type,
          privileges: construct_privileges,
          org_uid: current_account.organisation.org_uid,
          user_name: current_user.name
        )
      end

      def build_iam_jwt
        JWT.encode(payload, AuthHelper.get_iam_service_secret('task_service'))
      end

      def construct_privileges
        privileges.each_with_object({}) do |(privilege, _value), privilege_hsh|
          privilege_hsh[privilege.to_sym] = current_user.privileged_workspaces_cache(privilege.to_sym)
        end
      end

      def privileges
        TASK_PRIVILEGES
      end
    end
  end
end
