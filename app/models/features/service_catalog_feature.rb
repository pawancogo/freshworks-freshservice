class ServiceCatalogFeature < Features::Feature
	
	after_create :seed_data, :seed_reference_form
	after_commit :catalog_items_to_draft_status, on: :destroy
	
	include FeatureDependents
	
	private

	def seed_data
		return true if account.new_signup?
		SidekiqWorker.enqueue(RequestedItemEsUpdate,{})
		true
	end

  def seed_reference_form
		return true if account.new_signup?
		SidekiqWorker.enqueue(ServiceCatalogReferenceFormSeed, {})
	end

  def catalog_items_to_draft_status
		SidekiqWorker.enqueue(Catalog::ItemsBulkUpdateWorker, {params: {catalog_item: {visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]}}}) if account.subscription.active?
	end
	
end