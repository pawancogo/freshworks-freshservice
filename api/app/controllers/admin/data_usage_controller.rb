# frozen_string_literal: true

module Admin
  class DataUsageController < ApiApplicationController
    skip_before_action :before_load_object, :load_object, :after_load_object, only: [:show]

    before_action only: [:show] do |c|
      c.requires_temp_feature(:app_data_usage)
    end

    def show
      analytics = Admin::DataUsageAnalytics.new
      render_data(
        {
          iframe_url: analytics.iframe_url,
          expires_at: analytics.expires_at,
          contract_version: Admin::DataUsageAnalytics::CONTRACT_VERSION
        },
        status: :ok
      )
    end
  end
end
