# frozen_string_literal: true

module StatusPage
  class Authenticator < ::Channel::Iam::BaseAuthenticator
    class << self
      def path_feature_mapping
        @path_feature_mapping ||= {
          'default' => %i[status_page]
        }.freeze
      end
    end

    def build_headers
      super.tap do |hsh|
        hsh['host'] = full_domain unless skip_paths?
      end
    end

    private

    def payload
      {
        iss: 'fs-iam-service',
        iat: Time.now.to_i,
        exp: (Time.now.to_i + AuthHelper.token_expiry_time),
        user_id: current_user.id.to_s,
        user_name: current_user.name,
        account_id: current_account.id.to_s,
        privileges: construct_privileges(current_user)
      }
    end

    def full_domain
      status_page_config && status_page_config[:domain]
    end

    def status_page_id
      @status_page_id ||= (path.match(%r{\/api\/_\/status\/pages\/(\d+).*}) || path.match(%r{\/api\/v2\/status\/pages\/(\d+).*}))[1].to_i
    end

    def skip_paths?
      account_paths? || workspace_paths?
    end

    def account_paths?
      path.match?(%r{^\/api\/v2\/status\/pages\/?(\?.*)?$})
    end

    def workspace_paths?
      path.match?(%r{^\/api\/_\/status\/ws(/.*)?$})
    end

    def status_page_config
      @status_page_config ||= begin
        return nil if account_configs.empty?

        configs = account_configs.flat_map do |c|
          c.config[:status_pages]
        end
        configs.find { |config| config[:id] == status_page_id }
      end
    end

    def account_configs
      @account_configs ||= Config.unscoped_config(:status_page)
    end

    def construct_privileges(user)
      Privileges.for(user)
    end

    def build_iam_jwt
      JWT.encode(payload, STATUS_PAGE_CONFIG[:api_token])
    end
  end
end
