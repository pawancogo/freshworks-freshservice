# frozen_string_literal: true

module WorkflowService
  class Authenticator < ::Channel::Iam::BaseAuthenticator
    # Module 5 = asset. Default = alert_management; module 5 requires hardware_asset_management.
    MODULE_5_PATTERN = 'module/5'

    # This is used to authenticate the request from workflow service. It will return the JWT token.
    #
    class << self
      # Default feature required when path does not match module 5 (see #required_features).
      # Todo: https://freshworks.freshrelease.com/ws/FS/tasks/FS-164726
      def path_feature_mapping
        @path_feature_mapping ||= { 'default' => %i[alert_management] }.freeze
      end
    end

    # Require hardware_asset_management for module 5; otherwise require alert_management (default).
    def required_features
      path.to_s.include?(MODULE_5_PATTERN) ? %i[hardware_asset_management] : self.class.path_feature_mapping['default']
    end

    # overridden
    # to set workspace current for the request and to check if the user has access to the workspace.
    def admin_module?
      true
    end

    private

    # payload for the JWT token
    # @return [Hash] payload for the JWT token
    def payload
      super.tap do |hsh|
        hsh[:privileges] = construct_privileges(current_user)
      end
    end

    # to construct the privileges for the user
    # @param [User] user for whom the privileges are to be constructed
    def construct_privileges(user)
      Privileges.for(user)
    end

    # to build the JWT token
    # @return [String] JWT token
    def build_iam_jwt
      headers = { kid: 'authz1' }
      JWT.encode(payload, PRIVATE_KEY, 'RS256', headers)
    end
  end
end
