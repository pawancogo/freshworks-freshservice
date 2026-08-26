# frozen_string_literal: true
module MultiLingual
  class DeleteTranslationsWorker < BaseWorker
    sidekiq_options queue: :multi_lingual

    def perform(args)
      set_current_workspace(args[:workspace_id])
      module_type = args[:module_type]
      language = args[:language]
      delete_translated_files(module_type, language)
    end

    private

    def current_account
      Account.current
    end

    def set_current_workspace(display_id)
      @workspace = current_account.workspaces.find_by(display_id: display_id)
      @workspace.make_current
    end

    def delete_translated_files(module_type, language)
      entity_type = case module_type
        when 'service_catalog'
          %w(Catalog::Category Catalog::Item)
      end
      delete_condition = { workspace_id: @workspace.display_id, language: language , entity_type: entity_type}
      delete_records_in_batches(delete_condition)
    end

    def delete_records_in_batches(delete_condition)
      TranslatedFieldData.where(delete_condition).find_in_batches(batch_size: 200) do |records|
        TranslatedFieldData.where(id: records.map(&:id)).delete_all
      end
    end
  end
end
