class Cmdb::ApplicationCategory < ApplicationRecord

	self.table_name = "cmdb_application_categories"
	self.primary_key = :id

	include Software::SamHelper
	include ::UtilityConcerns::CentralService

	xss_sanitize  only: [:name], plain_sanitizer: [:name]

	belongs_to_account

	has_many :cmdb_applications, class_name: "Cmdb::Application", foreign_key: :category_id, dependent: :nullify

	validates_presence_of :name

	handle_record_not_unique(index: "index_cmdb_app_categories_on_account_id_name", message: { name: :taken })

	central_publishable central_target: :cmdb_application_category, blueprint: Software::ApplicationCategoryBlueprint

	class << self

		# Method to search (contains search) from DB with a given search string
		def search_categories args
			search_term = sanitize_value(args[:search_term])
			return [] if search_term.blank?

			no_of_results = args[:no_of_results].present? ? args[:no_of_results].to_i : ApiConstants::MAX_SUGGEST_RESULTS
			where(["name LIKE ?", "%#{search_term.strip}%"]).limit(no_of_results).to_a
		end

		def sanitize_value category
			category.blank? ? nil : trim(RailsFullSanitizer.sanitize(category.strip), columns_hash["name"].limit)
		end

	end
end
