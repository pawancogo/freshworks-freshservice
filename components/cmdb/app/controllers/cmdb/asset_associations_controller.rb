# frozen_string_literal: true
class Cmdb::AssetAssociationsController < Cmdb::ApplicationController
  include DefaultLocaleConcern
  skip_before_action :load_object, :build_object
  around_replica_for(actions: %i[assets_to_associate])
  before_action :sanitize_params, only: [:personalise_columns, :assets_to_associate]
  before_action :validate_params, :build_view, only: [:personalise_columns]
  before_action :validate_filter_params, :set_entity_record, :load_asset_objects, only: [:assets_to_associate]

  def personalise_columns
    if @item.save
      render_data(@item.data_set.merge(module: params[:module]))
    else
      render_custom_errors
    end
  end

  def assets_to_associate
    render_data(@response_data)
  end

  def my_assets_preview
    preview_fields = get_preview_fields
    util_obj = Cmdb::AssetAssociationUtil.new(module_name, :requester_portal, preview_fields)
    field_labels = util_obj.fields_labels
    asset_list, total_asset_count = util_obj.asset_fields_data(util_options, { user_id: User.current.id  })
    asset_response = { assets: asset_list}
    asset_response[:meta] = { labels: field_labels, total_count: total_asset_count } if params[:include_meta]
    render_data(asset_response)
  end

  def search_preview
    preview_fields = get_preview_fields
    all_assets = Cmdb::SearchAssetAssociation.new(module_name, :requester_portal, params, preview_fields).search_assets_with_fields
    render_data(all_assets)
  end

  private

  def feature_name
    FeatureConstants::CMDB
  end

  def sanitize_params
    ParamsHelper.assign_and_clean_params(Cmdb::AssetAssociationConstants::FIELD_MAPPING, params)
  end

  def validate_params
    @asset_association_filter = Cmdb::AssetAssociationValidation.new(params, true)
    render_custom_errors(@asset_association_filter, {} ) unless @asset_association_filter.valid?
  end

  def build_view
    filter_type_id = Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:asset_association_filter]
    filter_key = Cmdb::AssetAssociationUtil.association_filter_key(params[:module], params[:cmdb_request_type])
    filter_id = Cmdb::AssetAssociationConstants::ASSET_ASSOCIATION_MODULE_TO_FILTER_ID[filter_key]
    @item = Wf::PersonalisedColumnsView.find_by(user_id: User.current.id, filter_type_id: filter_type_id, filter_id: filter_id) || Wf::PersonalisedColumnsView.new
    @item.filter_type_id = filter_type_id
    @item.filter_id = filter_id
    @item.data_set = { fields: params[:fields] }
  end

  def validate_filter_params
    permissible_params = ApiConstants::DEFAULT_PARAMS + Cmdb::AssetAssociationConstants::ASSETS_TO_ASSOCIATE_PERMISSIBLE_PARAMS
    params.permit(permissible_params)
    @filter_validation = Cmdb::AssetAssociationFilterValidation.new(params)
    render_custom_errors(@filter_validation, @filter_validation.error_options) unless @filter_validation.valid?
  end

  def set_entity_record
    @entity = params[:entity]
    @entity_id = params[:entity_id]
    return if @entity_id.nil?
    @entity_record = @filter_validation.entity_record
  end

  def load_asset_objects
    @response_data = {}
    if search_assets?
      @response_data = Cmdb::SearchAssetAssociation.new(params[:entity], :agent_portal, params, nil, search_additional_params).search_assets_with_fields
    else
      util_obj = Cmdb::AssetAssociationUtil.new(params[:entity], :agent_portal, nil, params[:cmdb_request_type])
      if params[:include_meta]
        @response_data[:assets], total_assets_count = util_obj.asset_fields_data(util_options, filter_by_params, @entity_record)
        @response_data[:meta] = {labels: util_obj.fields_labels, total_count: total_assets_count}
      else
        @response_data[:assets] = util_obj.asset_fields_data(util_options, filter_by_params, @entity_record)
      end
    end
  end

  def filter_by_params
    params.slice(*Cmdb::AssetAssociationConstants::ASSETS_TO_ASSOCIATE_FILTERABLE_FIELDS)
  end

  def util_options
    opts = { page: params[:page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page], per_page: params[:per_page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page], request_uuid: request.uuid}
    opts.merge!(display_ids_to_exclude: params[:display_ids_to_exclude]&.map(&:to_i)) if params[:display_ids_to_exclude].present?
    opts.merge!(include_total_count: true) if params[:include_meta] || [:my_assets_preview, :search_preview].include?(@action)
    opts
  end

  def get_preview_fields
    fields = JSON.parse(params['asset_association_config'])
    return false unless Cmdb::AssetAssociationValidation.new({ fields: fields }).valid?
    fields.each { |field| field.deep_symbolize_keys! }
  end

  def module_name
    params[:module_name].to_sym
  end

  def search_assets?
    params[:search_term].present?
  end

  def search_additional_params
    additional_params = {}
    additional_params[:asset_ci_type_id] = Cmdb::CiType.find_from_cache({id: params['asset_type_id']})&.subtree_ids if params[:asset_type_id].present?
    additional_params[:asset_user_id] = params['user_id'] if params[:user_id]
    additional_params[:cmdb_request_type] = params[:cmdb_request_type] if params[:cmdb_request_type]
    params[:display_ids_to_exclude] = display_ids_to_exclude
    additional_params
  end

  def display_ids_to_exclude
    return if @entity_record.blank?
    if Cmdb::AssetAssociationConstants::SERVICE_REQ_TYPE_IDENTIFIER.eql?(params[:cmdb_request_type])
      @entity_record.config_service_items.limit(Cmdb::AssetAssociationConstants::MAX_ASSETS_TO_EXCLUDE).map(&:display_id)
    else
      @entity_record.config_items.limit(Cmdb::AssetAssociationConstants::MAX_ASSETS_TO_EXCLUDE).map(&:display_id)
    end
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields(Cmdb::AssetAssociationConstants::FIELD_MAPPING.invert, item)
  end

  def error_options_mappings
    Cmdb::AssetAssociationConstants::FIELD_MAPPING.invert
  end
end
