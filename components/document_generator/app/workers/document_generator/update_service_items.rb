# frozen_string_literal: true

module DocumentGenerator
  class UpdateServiceItems < BaseWorker
    sidekiq_options queue: :document_generator

    def perform(args = {})
      @mark_as_draft = args[:mark_as_draft]
      send(args[:action].to_sym, args[:template_id])
    rescue StandardError => e
      Result::ErrorHandler.call(e)
    end

    def update(template_id)
      Catalog::Item.where(template_id:).includes(:document_template).find_each(batch_size: 50) do |item|
        item.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft] if @mark_as_draft
        item.auto_gen_document = false if item.auto_gen_document && !item.all_doc_placeholders_mapped?
        item.save! if item.changed?
      end
    end

    def destroy(template_id)
      Catalog::Item.where(template_id:).includes(:document_template).find_each(batch_size: 50) do |item|
        item.configs = item.configs.except('doc_field_mapping', 'placeholder_mappings')
        item.template_id = nil
        item.item_type = Catalog::ItemConstants::ITEM_TYPE[:permanent]
        item.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
        item.save!
      end
    end
  end
end
