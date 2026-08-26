# frozen_string_literal: true

class Software::AppInstallationFilterValidation < FilterValidation
	attr_accessor :app_id, :asset_id, :search_term, :order_by, :order_type, :include, :include_array, :config_item_id, :application_version, :installed_date, :installation_path

	validates :order_by, custom_inclusion: { in: Software::AppInstallationConstants::APPLICATIONS_ORDER_BY }
	validates :order_type, custom_inclusion: { in: ApiConstants::ORDER_TYPE }
	validates :include, data_type: { rules: String }
	validates :search_term, data_type: { rules: String, allow_nil: false }, custom_length: { minimum: Software::AppInstallationConstants::MIN_LENGTH_STRING, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
	validate :validate_app_installations_include, if: -> { include && errors[:include].blank? && @action == "applications" }
	validates :app_id, :asset_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param}, if: -> { @action == "applications" }

	validates :config_item_id, required: true, if: -> { @action == "create" }
	validates :config_item_id, custom_numericality: { only_integer: true, greater_than: 0 }
	validates :installation_path, :application_version, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
	validates :installed_date, {date_time: { allow_nil: true }}
	validate :validate_upsert_installations, if: -> { @action == 'upsert_installations' }

	def initialize(request_params, item = nil, allow_string_param = true)
		@request_params = request_params
		super(request_params, item, allow_string_param)
	end 

	def validate_app_installations_include
			@include_array = include.split(',').map!(&:strip)
			sideloads = Software::AppInstallationConstants::APPLICATIONS_SIDE_LOADING
  	unless @include_array.present? && (@include_array - sideloads).blank?
    		errors.add(:include, :not_included, list: (sideloads).join(', '))
  	end    	
	  end

	  def validate_upsert_installations
	    errors.add(:installations, :missing_field) and return unless @request_params['application_installation'].key?(:installations)
	    installations = @request_params['application_installation'][:installations]
	    if !installations.is_a?(Array) || installations.any? { |installation| !ParamsHelper.hash_like?(installation) }
	    	errors.add(:installations, :invalid_array_contents, expected_data_type: :objects)
	    	return
	    end
	    return unless installations.size > Software::AppInstallationConstants::MAX_BULK_ITEMS
	    errors.add(:name, :bulk_api_limit_exceed, resource: 'installations', current: installations.size, max: Software::AppInstallationConstants::MAX_BULK_ITEMS)
	  end
end
