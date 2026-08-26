# frozen_string_literal: true
module Catalog
  class DocumentGenerator < BaseWorker
    sidekiq_options queue: :document_generator
    def perform(params)
      Rails.logger.tagged('DocumentGenerator') do
        start_time = Time.current
        params[:parent_entity] = Account.current.requested_catalog_items.find_by(id: params[:parent_entity_id])
        ::DocumentGenerator::GeneratePdf.new(params).generate_pdf
        end_time = Time.current
        Rails.logger.info("Overall time taken: #{end_time - start_time} seconds")
      end
    end
  end
end
