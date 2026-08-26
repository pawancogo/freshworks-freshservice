class Software::ApplicationCategoriesController < Software::ApplicationController

	before_action :validate_filter_params, only: [:suggest]

	def suggest
		search_params = { search_term: (params[:search_term] || params[:q]), no_of_results: params[:no_of_results] }
		@items = Cmdb::ApplicationCategory.search_categories(search_params)
		render_view(Software::ApplicationCategoryBlueprint, @items, :ok, {view: :associated_skeleton, root: :application_categories})
	end

	private

		# Validation methods - START
		def validate_filter_params
			params.permit(*Software::AppCategoryConstants::SUGGEST_FIELDS, *ApiConstants::DEFAULT_PARAMS)
			app_filter = Software::AppCategoryFilterValidation.new(params)
			render_errors(app_filter.errors, app_filter.error_options) unless app_filter.valid?
		end
		# Validation methods - END

		def feature_name
			FeatureConstants::CMDB
		end

end
