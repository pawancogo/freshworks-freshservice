# frozen_string_literal: true

module Ocs
  class Authenticator < ::Channel::Iam::BaseAuthenticator
    class << self
      def path_feature_mapping
        @path_feature_mapping ||= {
          'default' => %i[oncall_scheduling]
        }.freeze
      end
    end

    private

    PRIVATE_KEY = OpenSSL::PKey::RSA.new(File.read('config/cert/iam-private.pem'))

    private_constant :PRIVATE_KEY

    def build_iam_jwt
      headers = { kid: 'authz1' }
      JWT.encode(payload, PRIVATE_KEY, 'RS256', headers)
    end

    def payload
      super.tap do |hsh|
        hsh[:privileges] = construct_fsoncall_privilege(current_user)
      end
    end

    def construct_fsoncall_privilege(user)
      Privileges.for(user, path, method)
    end
  end
end
