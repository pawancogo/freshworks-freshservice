# frozen_string_literal: true

module ESignature
  class EsignDataDestroyer < BaseWorker
    include ESignature::Utils
    sidekiq_options queue: :document_generator, retry: 1
    attr_accessor :esign_provider_app_id

    def perform(args = {})
      begin
        @esign_provider_app_id = args[:esign_provider_app_id]
        update_esign_provider_for_workspaces
        update_esign_provider_for_templates
        cancel_esign_requests if args[:cancel_requests]
      rescue => e
        Rails.logger.tagged('ESIGN_DATA_DESTROYER') { Rails.logger.error("account_id:#{Account.current.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}") }
      end
    end

    private

    def update_esign_provider_for_workspaces
      Account.current.workspaces.includes(:esign_settings_config).find_each(batch_size: 200) do |workspace|
        if !workspace.global_workspace? && workspace.esign_app_id == esign_provider_app_id
          workspace.make_current
          workspace.update_esign_settings
        end
      end
    end

    def update_esign_provider_for_templates
      DocumentTemplate.where(esign_app_id: esign_provider_app_id).find_each(batch_size: 200) do |template|
        template.update(esign_app_id: nil)
      end
    end

    def cancel_esign_requests
      Account.current.catalog_requested_documents.active
        .where(status: :signature_awaiting, esign_app_id: esign_provider_app_id)
        .find_each(batch_size: 200) do |requested_document|
          requested_document.perform_cancellation
        end
    end
  end
end
