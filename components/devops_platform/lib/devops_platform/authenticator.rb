# frozen_string_literal: true

module DevopsPlatform
  class Authenticator < ::Channel::Iam::BaseAuthenticator
    class << self
      def path_feature_mapping
        @path_feature_mapping ||= {
          'default' => %i[devops_platform]
        }.freeze
      end
    end

    private

    PRIVATE_KEY = OpenSSL::PKey::RSA.new(File.read('config/cert/iam-private.pem'))

    def build_iam_jwt
      headers = { kid: 'authz1' }
      JWT.encode(payload, PRIVATE_KEY, 'RS256', headers)
    end

    def payload
      super.tap do |payload_hash| # short cirut operation to push 1=true and 0=false
        payload_hash[:privileges] = current_user.privilege?(:admin_tasks) && 1 || 0
      end
    end
  end
end
