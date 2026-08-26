# frozen_string_literal: true
module Asset::RelationshipConcern
  extend ActiveSupport::Concern
  include Asset::RelationshipConstants

  private

  def feature_name
    FeatureConstants::CMDB
  end

  # RelationshipMap & Relationship controllers callbacks - start
  def load_module_object # params[:module_name] will be assets, agents, requesters, departments, application.
    conditions = { }
    module_name = (MODULES_WITH_ALT_ASSOCIATION_NAME[params[:module_name].to_sym] || params[:module_name])
    module_name.eql?('config_items') ? conditions[:display_id] = params[:id] : conditions[:id] = params[:id]
    @module_obj = current_account.send(module_name).find_by(conditions)
    log_and_render_404(params[:id]) and return unless @module_obj
    access_denied if (params[:module_name].eql?('assets') || params[:module_name].eql?('services')) && !current_user.has_asset_permission?(@module_obj)
    access_denied if params[:module_name].eql?('applications') && !current_user.privilege?(:manage_ci, @module_obj, options: { workspace_id: @module_obj.workspace_id })
  end

  def validate_bulk_params
    cname_param = ParamsHelper.hash_like?(params[cname]) ? params[cname] : {}
    render_errors({relationships: :missing_field}) and return unless cname_param.key?(:relationships)
    @create_entities = cname_param[:relationships]
    render_errors({relationships: :invalid_array_contents}, expected_data_type: :objects) and return if !@create_entities.is_a?(Array) || @create_entities.any? { |entity| !ParamsHelper.hash_like?(entity) }
    render_request_error(:bulk_api_limit_exceed, 400, {resource: 'relationships', current: @create_entities.size, max: Asset::RelationshipConstants::MAX_BULK_ITEMS}) if @create_entities.size > Asset::RelationshipConstants::MAX_BULK_ITEMS
  end

  def validate_user_ids
    return if Account.current.relationship_api_replace_user_id_with_agent_id?
    %w(primary secondary).each do |type|
      if params[cname]["#{type}_type".to_sym] == 'agent'
        return render_errors({ "#{type}_id": :invalid_agent}, {agent: params[cname]["#{type}_id".to_sym].to_i}) if !Agent.where(user_id: params[cname]["#{type}_id".to_sym]).exists?
      end
    end
  end

  def sanitize_param_values_for_agent
    return if Account.current.relationship_api_replace_user_id_with_agent_id?
    %w(primary secondary).each do |type|
      params[cname]["#{type}_id".to_sym] = Agent.find_by(user_id: params[cname]["#{type}_id".to_sym]).id if params[cname]["#{type}_type".to_sym] == 'agent'
    end
  end

  def set_asset_display_id_to_id_hash
    display_ids = []
    display_ids << params[cname][:primary_id] if params[cname][:primary_type] == 'asset'
    display_ids << params[cname][:secondary_id] if params[cname][:secondary_type] == 'asset'
    @asset_display_id_to_id = Cmdb::ConfigItem.find_all_by_param(display_ids).each_with_object({}) do |asset, hsh|
      hsh[asset.display_id] = asset.id
    end
  end

  def sanitize_param_field_values
    params[cname][:primary_id] = @asset_display_id_to_id[params[cname][:primary_id]] if params[cname][:primary_type] == 'asset'
    params[cname][:secondary_id] = @asset_display_id_to_id[params[cname][:secondary_id]] if params[cname][:secondary_type] == 'asset'
    params[cname][:primary_type] = Asset::RelationshipConstants::NODE_KLASS_BY_MODULE_NAME[params[cname][:primary_type].pluralize.to_sym].to_s
    params[cname][:secondary_type] = Asset::RelationshipConstants::NODE_KLASS_BY_MODULE_NAME[params[cname][:secondary_type].pluralize.to_sym].to_s
  end
  # RelationshipMap & Relationship controllers callbacks - end
end
