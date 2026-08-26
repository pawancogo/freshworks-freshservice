# frozen_string_literal: true

class Cmdb::ItilVendorsImport < BaseWorker
	sidekiq_options queue: :itil_vendors_import

	def perform(vendors_params)
		Cmdb::ItilVendorsImportWorker.new(vendors_params).perform
	end
end
