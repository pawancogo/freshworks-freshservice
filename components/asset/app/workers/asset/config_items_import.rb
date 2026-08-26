class Asset::ConfigItemsImport < BaseWorker

	sidekiq_options queue: :configItemsImport

	def perform(items_params)
		Asset::ConfigItemsImportWorker.new(items_params).perform
	end
end
