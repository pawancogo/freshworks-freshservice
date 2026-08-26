# frozen_string_literal: true

class Cmdb::ItilProductsImport < BaseWorker
	sidekiq_options queue: :itil_products_import

	def perform(products_params)
		Cmdb::ItilProductsImportWorker.new(products_params).perform
	end
end
