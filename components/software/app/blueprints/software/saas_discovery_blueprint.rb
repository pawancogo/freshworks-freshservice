# frozen_string_literal: true
module Software
  class SaasDiscoveryBlueprint < ApplicationBlueprint
    view :private_index do
      include_view :overview
      fields :config_name, :credential_verification, :app_sync_status, :app_user_sync_status, :app_user_usage_sync_status, :current_step, :last_sync_time, :next_scheduled_time, :error_message, :total_app_count, :success_app_count, :usage_sync_period, :error_report_status, :error_report_available
      field :error_csv_path do |sync_status|
        sync_status[:error_csv_path].present? ? CloudAdapter::Storage.url_for(sync_status[:error_csv_path], S3_CONFIG[:temp_bucket], { action: :get, expires_in: 300 }) : nil
      end
    end

    view :private_sync_now do
      include_view :private_index
    end

    view :overview do
      fields :config_id, :overall_status
      field :integration_id do |sync_status|
        sync_status[:integration].downcase
      end
      field :integration_display_name do |sync_status|
        Software::SaasDiscoveryConstants::FO_APP_ID_VS_APP_NAME[sync_status[:integration].downcase]
      end
      field :image_url do |sync_status|
        Software::SaasDiscoveryConstants::SAAS_APP_LOGO_URLS[sync_status[:integration].downcase]
      end
    end
  end
end
