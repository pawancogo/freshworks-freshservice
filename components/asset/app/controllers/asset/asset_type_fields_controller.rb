# frozen_string_literal: true

class Asset::AssetTypeFieldsController < Asset::ApplicationController

	include Asset::AssetTypeFieldsHelper
  include Asset::CloudAssetTypeFieldsHelper
	include DefaultLocaleConcern
	include Cmdb::CmdbConstants
	include Asset::Filters::Constants
	include Asset::AssetFilter
	skip_before_action :load_object
	before_action :validate_params, only: [:edit_default_fields]
	before_action :validate_param_values, only: [:update_default_fields]
	before_action :load_parent_asset_type, only: [:fields]

	def index
		if params[:field_type] == "default_fields"
			render_data({ default_fields: default_asset_fields })
		elsif params[:field_type] == "type_fields"
			render_data({ type_fields: type_fields, meta: { type_fields_count: current_account.ci_type_fields.joins(:ci_type).visible.where('cmdb_ci_types.disabled = 0 AND ci_type_id != 0 AND ci_type_id IS NOT NULL').count }})
		else
			render_errors({field_type: :invalid_param_value})
		end
	end

	def validate_filter_params
		params.permit(ApiConstants::DEFAULT_INDEX_FIELDS + ['field_type'] + ['include_field_name'])
		@filter = Asset::AssetTypeFieldFilterValidation.new(params, nil, true)
		render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
	end

	def fields
		fields = default_fields_hash(@asset_type).concat(custom_type_fields)
		@response_data = {asset_type_fields: fields}
		render '/response'
	end

	def edit_default_fields
		if params[:group_by]
			resp = { default_fields: default_fields_hash }
		else
			@fields = default_fields
			resp = { default_fields: edit_default_fields_response }
		end
		render_data(resp)
	end

	def impact
		@response_data = default_fields.select { |k, _v| k.eql?('impact') }['impact'].merge({id: nil, name: 'impact', asset_type_id: nil, created_at: nil, updated_at: nil})
		render '/response'
	end

	def update_default_fields
		fields = params[cname]["default_fields"]
		saved_fields = default_fields_scoper
		saved_fields_names = saved_fields.map {|field| field[:name]}
		field_objects_to_save = []
		fields.each do |field|
			if saved_fields_names.include?(field["name"])
				field_obj = saved_fields.detect { |saved_field| saved_field.name == field["name"] }
			else
				field_hash = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.deep_dup[field["name"]].except(:category, :field_choices)
				field_hash["is_unique"] = false
				field_hash["name"] = field["name"]
				field_obj = current_account.ci_type_fields.build(field_hash)
			end
			field_obj.required = (Cmdb::CmdbConstants::DEFAULT_MANDATORY_FIELDS.include?(field["name"])) ? true : ( field["required"].nil? ? false : field["required"])
			field_obj.is_unique = (Cmdb::CmdbConstants::ALLOWED_UNIQUE_FIELDS.include?(field["name"]) && field["is_unique"].present?) ? field["is_unique"] : false
			if field["name"] == "asset_tag"
				field_obj[:field_options][:prefix] = RailsFullSanitizer.sanitize(field["prefix"].to_s) unless field["prefix"].nil?
				field_obj[:field_options][:auto_generate] = field["auto_generate"] unless field["auto_generate"].nil?
			end
			field_objects_to_save << field_obj
		end
		failed_fields = []
		succedded_fields = []
		ActiveRecord::Base.transaction do
			field_objects_to_save.each do |field_obj|
				field_obj.save ? succedded_fields << field_obj : failed_fields << construct_failed_field_hash(field_obj)
			end
			succedded_fields = [] and raise ActiveRecord::Rollback if failed_fields.present?
		end
		render_data(update_default_fields_response(succedded_fields, failed_fields), status: failed_fields.present? ? 400 : 200)
	end

	private 

		# for update_default_field action 
		def validate_param_values
			params[cname].permit(*ApiConstants::DEFAULT_PARAMS, "default_fields", "default_fields" => Cmdb::CmdbConstants::ALLOWED_API_FIELDS)
			validatation = Asset::AssetTypeFieldValidation.new(params)
			render_errors(validatation.errors, validatation.error_options) unless validatation.valid?
		end

		def load_parent_asset_type # Needed here in controller to find the item by id
			@asset_type = current_account.ci_types.find_by(id: params[:id])
			log_and_render_404 unless @asset_type
		end

		# for edit_default_field action
		def validate_params
			params_arr = *ApiConstants::DEFAULT_PARAMS
			params_arr << %w(group_by) if private_api?
			params.permit(params_arr)
			@filter = Asset::AssetDefaultFieldValidation.new(params)
			render_errors(@filter.errors, @filter.error_options) unless @filter.valid?
		end

		def construct_failed_field_hash field
	      	field_hash = { name: field.name, errors: {} }
	      	field.errors.messages.each do |error_field, error_reasons|
	      		field_hash[:errors][error_field] = error_reasons.join(', ') #error_reasons may contain multiple validation failures for that field.
	      	end
	      	field_hash
      	end

  def custom_type_fields
    custom_fields = asset_fields_hash(@asset_type).compact
    if params[:except_cloud_discovery_fields] && Current.private_api?
      cloud_discovery_field_ids = fetch_cloud_discovery_fields(@asset_type).map(&:id)
      custom_fields.each do |field_group|
        field_group[:fields].each { |field| field[:is_cloud_discovery_field] = cloud_discovery_field_ids.include?(field[:id]) }
      end
    end
    custom_fields
  end

		def set_locale
			super if Current.private_api?
		end

		def update_default_fields_response(succedded_fields, failed_fields)
			(failed_fields || []).each { |item| item[:errors] = ErrorHelper.format_error(item[:errors], item[:error_options] || {}) }
			log_error_response failed_fields if failed_fields.present?
			response_hash = {}
			if succedded_fields.present?
				response_hash[:default_fields] = succedded_fields.map do |field|
					{
					name: field.name,
					label: field.label,
					required: field.required,
					is_unique: field.is_unique,
					col_type: field.col_type,
					field_options: field.field_options
					}
				end
			else
				response_hash[:default_fields] = failed_fields.map do |field|
					{
						name: field[:name],
						errors: field[:errors].map do |error|
							{
								field: error.field,
								message: error.message,
								code: error.code
							}
						end
					}
				end
			end
			response_hash
		end

		def order_default_fields(fields)
			sort_order = fields.keys
			sort_order.delete('workspace')
			sort_order.insert(sort_order.index('ci_type') + 1, 'workspace')
			fields.sort_by { |key, _value| sort_order.index(key) }.to_h
		end

		def edit_default_fields_response
			@fields = order_default_fields(@fields) if Account.current.multi_workspace_mode?
			@fields.each_with_object([]) do |(key, value), array|
				array << {
					name: key,
					label: value[:label],
					required: value[:required],
					is_unique: value[:is_unique],
					category: value[:category],
					col_type: value[:col_type],
					field_options: value[:field_options]
				}
			end
		end

	  def default_asset_fields
			fields = []
      all_assets_view_fields.each do |field|
				fields << { name: field[:name], label: I18n.t(field[:label]) }
			end
			fields
		end

		def type_fields
			fields = []
			ancestry = asset_types_vs_ancestry
			current_account.ci_type_fields.joins(:ci_type).visible.select(:id, :name, :ci_type_id, :field_type, :label).where('cmdb_ci_types.disabled = 0 AND ci_type_id != 0 AND ci_type_id IS NOT NULL').paginate(page: params[:page] || 1, per_page: params[:per_page] || ASSET_DISPLAY_DEFAULT_TYPE_FIELDS_PER_PAGE).order(:id).each do |type_field|
				fields << { type_field_id: type_field.id, label: type_field.label, ancestry: ancestry[type_field.ci_type_id] }.merge((params[:include_field_name] == 'true') ? { name: type_field.name } : {})
			end
			fields
		end

  def all_assets_view_fields
  	Asset::FieldsWrapper.new.asset_association_fields
  end

		def asset_types_vs_ancestry
			ancestry = {}
			ci_types_map = Cmdb::CiType.ci_types_by_id_map
			ci_types_map.each do |ci_type_id, ci_type|
				if ci_type.ancestry.nil?
					ancestry[ci_type_id] = [ ci_type.label ]
				else
					current_labels = []
					ci_type.ancestry.split('/').each { |path_id| current_labels << ci_types_map[path_id.to_i]&.label }
					current_labels << ci_type.label
					ancestry[ci_type_id] = current_labels
				end
			end
			ancestry
		end

		def allowed_to_access?
			(current_action?('fields') && ember_source?) ? api_current_user.privilege?(:view_ci) : super
		end
end
