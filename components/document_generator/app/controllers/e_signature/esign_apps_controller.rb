# frozen_string_literal: true
module ESignature
  class EsignAppsController < DocumentGenerator::ApplicationController
    include DocumentGenerator::SignatureUtils

    before_action :validate_esign_provider_name, only: [:destroy, :stats]
    skip_before_action :load_object

    def index
      response = sanitized_esign_apps
      return render_request_error(:internal_error, 500) if response.kind_of?(Hash) && response[:error].present?
      render_data({esign_apps: response})
    end

    def destroy
      esign_provider_app_id = MarketplaceConfig::MKP_EXTENSION_IDS[params[:esign_provider]]
      cancel_requests = params[:cancel_requests] == 'true'
      args = {"esign_provider_app_id": esign_provider_app_id, "cancel_requests": cancel_requests}
      SidekiqWorker.enqueue(ESignature::EsignDataDestroyer, args)
      render '/response', status: :accepted
    end

    def stats
      esign_provider_id = MarketplaceConfig::MKP_EXTENSION_IDS[params[:esign_provider]]
      visible_ws_ids = Workspace.visible.pluck(:display_id)
      @response_data = build_stats(params[:esign_provider], template_counts(esign_provider_id, visible_ws_ids), workspace_counts(esign_provider_id, visible_ws_ids))
      render '/response', status: :ok
    end

    private

    def template_counts(esign_provider_id, visible_ws_ids)
      Account.current.document_templates.not_deleted.where(esign_app_id: esign_provider_id, workspace_id: visible_ws_ids).count
    end

    def workspace_counts(esign_provider_id, visible_ws_ids)
      Config.unscoped_config(:esign_settings).where(workspace_id: visible_ws_ids).count { |ws_config| ws_config.config[:esign_app_id] == esign_provider_id }
    end

    def build_stats(esign_provider_name, template_counts, config_counts)
      {
        provider:        esign_provider_name,
        workspace_count: config_counts,
        template_count:  template_counts
      }
    end

    def validate_esign_provider_name
      esign_provider_id = MarketplaceConfig::MKP_EXTENSION_IDS[params[:esign_provider]]
      return if esign_provider_id.present? && marketplace_installed_esign_apps.any? { |app| app[:id] == esign_provider_id }
      @response_data = { error: I18n.t('js_translations.document_template.invalid_e_sign_provider') }
      render '/response', status: :bad_request
    end
  end
end
