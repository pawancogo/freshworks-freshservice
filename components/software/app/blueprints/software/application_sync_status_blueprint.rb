# frozen_string_literal: true
module Software
  class ApplicationSyncStatusBlueprint < ApplicationBlueprint
    view :index do
      fields :application_id, :app_user_sync_status, :app_user_usage_sync_status, :total_user_count, :success_user_count, :overall_status, :has_sync_status, :config_id
      field :integration_id do |sync_status|
        sync_status[:integration]&.downcase
      end
    end

    view :show do
      include_view :index
    end
  end
end
