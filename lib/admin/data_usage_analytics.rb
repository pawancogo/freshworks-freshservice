# frozen_string_literal: true

module Admin
  # Builds the signed JWT and Freshvisuals iframe URL for the Admin "Data usage" surface.
  class DataUsageAnalytics
    include Itil::AnalyticReports::AuthHelper
    include DewHelper

    CONTRACT_VERSION = 1
    CONTRACT_SURFACE = 'admin_data_usage'

    def initialize(user: User.current)
      @user = user
    end

    def iframe_url
      auth_params  = "auth=#{jwt_token}&appName=#{FRESHVISUALS_CONFIG['app_data_usage_client_name']}"
      theme_params = "&mode=#{classic_ui_enabled? ? 'classic' : 'dew'}&theme=#{@user.theme_preference}"
      "#{FRESHVISUALS_CONFIG['base_url']}/?#{auth_params}&route=admin-data-usage#{theme_params}"
    end

    def expires_at
      Time.at(claims['exp'].to_i).utc.iso8601
    end

    private

    def jwt_token
      @jwt_token ||= JWT.encode(claims, FRESHVISUALS_CONFIG['app_data_usage_client_secret'], 'HS256')
    end

    def claims
      @claims ||= token_payload(@user).merge(
        'surface'          => CONTRACT_SURFACE,
        'contract_version' => CONTRACT_VERSION,
        'productName'      => 'Freshservice',
        'roles'            => '{"global":"View"}'
      )
    end
  end
end
