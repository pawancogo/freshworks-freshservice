# frozen_string_literal: true
module DocumentGenerator
  class StorageAppsController < DocumentGenerator::ApplicationController
    include DocumentGenerator::StorageUtils

    before_action :resolve_storage_provider_app_id, only: [:stats, :destroy]
    before_action :validate_storage_provider_name, only: [:stats, :destroy]
    skip_before_action :load_object

    def index
      response = get_storage_apps
      return render_request_error(:internal_error, 500) if response.kind_of?(Hash) && response[:error].present?
      render_data({storage_apps: response})
    end

    def stats
      visible_ws_ids = Workspace.visible.pluck(:display_id)
      @response_data = build_stats(template_counts(@storage_provider_app_id, visible_ws_ids))
      render '/response', status: :ok
    end

    def destroy
      args = {"storage_provider_app_id": @storage_provider_app_id}
      SidekiqWorker.enqueue(DocumentGenerator::StorageDataDestroyer, args)
      render '/response', status: :accepted
    end

    private

    def resolve_storage_provider_app_id
      @storage_provider_app_id = MarketplaceConfig::MKP_EXTENSION_IDS[params[:storage_provider]]
    end

    def template_counts(storage_provider_id, visible_ws_ids)
      Account.current.document_templates.not_deleted.where(storage_app_id: storage_provider_id, workspace_id: visible_ws_ids).count
    end

    def build_stats(template_counts)
      {
        stats: {
          template_count: template_counts
        }
      }
    end

    def validate_storage_provider_name
      return if @storage_provider_app_id.present? && marketplace_installed_storage_apps.any? { |app| app[:id] == @storage_provider_app_id }
      @response_data = { error: I18n.t('js_translations.document_template.invalid_storage_provider') }
      render '/response', status: :bad_request
    end
  end
end
