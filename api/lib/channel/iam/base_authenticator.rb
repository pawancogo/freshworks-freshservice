# frozen_string_literal: true

module Channel
  module Iam
    class BaseAuthenticator
      attr_reader :path, :method

      def initialize(path, method = nil)
        @path = path
        @method = method
      end

      def required_features
        path_feature_mapping = self.class.path_feature_mapping
        path_feature_mapping.key?(path) ? path_feature_mapping[path] : path_feature_mapping['default']
      end

      def build_headers
        {
          'authorization' => "Bearer #{build_iam_jwt}"
        }
      end

      # can be overridden in corresponding authenticators to check whether we need to set workspace current or not
      def admin_module?
        false
      end

      def public_api?
        path.starts_with?('/api/v2/')
      end

      def guest_api?
        false
      end

      private

      # custom defined in child authenticator classes with logic specific to the client
      def build_iam_jwt
        raise NotImplementedError
      end

      def current_account
        @account ||= Account.current
      end

      def current_user
        @user ||= User.current
      end

      def current_workspace
        @workspace ||= Workspace.current
      end

      def workspace_id
        @workspace_id ||= current_workspace.display_id
      end

      def payload
        base = {
          iss: 'fs-iam-service',
          iat: Time.now.to_i,
          exp: (Time.now.to_i + AuthHelper.token_expiry_time),
          user_id: current_user.id.to_s,
          product: 'freshservice',
          account_id: current_account.id.to_s,
          freshid_account_id: current_account.freshid_account_id.to_s,
          account_domain: current_account.full_domain,
          org_id: '',
          type: current_user.agent? ? 'agent' : 'requester',
          org_user_id: ''
        }
        base[:original_user_id] = Current.original_user.to_s if Current.original_user.present?
        base
      end
    end
  end
end
