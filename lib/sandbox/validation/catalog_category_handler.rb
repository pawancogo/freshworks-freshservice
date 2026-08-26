class Sandbox::Validation::CatalogCategoryHandler
	include Sandbox::Constants

	def perform_validation(model_data)
		@validation_message = {}
	    validate_deletion(model_data[OPERATION_DELETED]) if model_data[OPERATION_DELETED].present?
	end

	private

	def validate_deletion(data)
		obj_ids = data.keys.map { |file_name| file_name[0..-5].to_i }
		objects = scoper.where("id IN (?)",obj_ids)
		check_catalog_items_present(objects)
	end


	def check_catalog_items_present(catalog_categories)
		catalog_category_names = catalog_categories.select { |catalog_category| catalog_category.catalog_items.active.count < 0 }.map(&:name)
		@validation_error ||= true; @validation_message[:catalog_category] = "#{catalog_category_names.join(',')} has category items. So it cannot be deleted." if catalog_category_names.present?
	end

	def scoper
		Account.current.catalog_categories
	end
end