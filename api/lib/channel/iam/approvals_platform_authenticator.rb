# frozen_string_literal: true

module Channel
  module Iam
    class ApprovalsPlatformAuthenticator < BaseAuthenticator
      class << self
        def path_feature_mapping
          @path_feature_mapping ||= {
            'default' => []
          }.freeze
        end
      end

      def build_headers
        super.tap do |hsh|
          hsh['http_user_agent'] = Thread.current[:http_user_agent].to_s
        end
      end

      private

      def payload
        super.tap do |hsh|
          hsh[:user_name] = current_user.name rescue current_user[:name]
          hsh[:type] = user_type
          hsh[:privileges] = construct_privileges(current_user)
        end
      end

      def user_type
        if current_user.system_user?
          'system'
        elsif current_user.agent?
          'agent'
        else
          'requester'
        end
      end

      def build_iam_jwt
        JWT.encode(payload, APPROVALS_SERVICE_CONFIG[:api_token])
      end

      def construct_privileges(user)
        privileges.each_with_object({}) do |(privilege, _value), privilege_hsh|
          privilege_hsh[privilege.to_sym] = current_user.privileged_workspaces_cache(privilege.to_sym)
        end
      end

      def privileges
        @@privileges ||= YAML.load_file(Rails.root.join('config/approvals_service_privileges.yml'))[:privileges]
      end
    end
  end
end

# Channel::Iam::ApprovalsPlatformAuthenticator.new.send(:build_iam_jwt)
