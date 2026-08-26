# frozen_string_literal: true
class Cmdb::AssetsToAssociateConditionBuilder
  def initialize(entity_record, display_ids_to_exclude, filter_by = nil) # for now, filter_by can contain user_id or asset_type_id or cmdb_request_type.
    @entity_record = entity_record
    @display_ids_to_exclude = display_ids_to_exclude
    filter_by.each do |field, value|
      instance_variable_set("@#{field}", value)
    end
  end

  def filter_condition_for_db
    user_condition = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.user_id = ?", user_id]) if user_id.present?
    asset_type_condition = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.ci_type_id in (?)", asset_type_subtree_ids]) if asset_type_id.present?
    exclude_display_ids  = asset_display_ids_to_exclude
    disp_ids_exclude_condition = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.display_id not in (?)", exclude_display_ids]) if exclude_display_ids.present?
    workspace_id_condition = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.workspace_id in (?)", Account.current.workspaces_from_cache_by_display_ids.keys])
    [ user_condition, asset_type_condition, disp_ids_exclude_condition, workspace_id_condition ].compact.join(' AND ')
  end

  def filter_condition_for_search(filter_config_length)
    conditions = []
    conditions << "user_id: #{user_id}" if user_id.present?
    conditions << "ci_type_id: #{asset_type_subtree_ids.join(', ')}" if asset_type_id.present?
    display_ids_exclude_condition(conditions, filter_config_length)
    conditions << "workspace_id: #{Account.current.workspaces_from_cache_by_display_ids.keys.join(', ')}"
    conditions.join(' AND ')
  end

  private

  attr_reader :entity_record, :display_ids_to_exclude, :user_id, :asset_type_id, :cmdb_request_type

  def display_ids_exclude_condition(conditions, filter_config_length)
    conditions_length = conditions.sum(&:size) + filter_config_length
    asset_display_ids_to_exclude&.each_slice(Cmdb::AssetAssociationConstants::MAX_FRESHQUERY_TERM_LIMIT) do |display_ids|
      display_ids = packable_display_ids(display_ids, Cmdb::AssetAssociationConstants::MAX_PACKABLE_FRESHQUERY_SIZE - conditions_length)
      if display_ids.size > 0
        current_query = "-display_id: #{display_ids.join(',')}"
        conditions << current_query
        conditions_length += current_query.size
      end
      return if display_ids.size < Cmdb::AssetAssociationConstants::MAX_FRESHQUERY_TERM_LIMIT
    end
  end

  def packable_display_ids(display_ids, length)
    selected_display_ids = []
    display_ids.each do |display_id|
      length -= (display_id.to_s.length + 1)
      break if length < 0
      selected_display_ids << display_id
    end
    selected_display_ids
  end

  def asset_display_ids_to_exclude
    reserved_assets_display_ids || display_ids_to_exclude
  end

  def reserved_assets_display_ids
    return if entity_record.blank?
    if Cmdb::AssetAssociationConstants::SERVICE_REQ_TYPE_IDENTIFIER.eql?(cmdb_request_type)
      entity_record.config_service_items.limit(Cmdb::AssetAssociationConstants::MAX_ASSETS_TO_EXCLUDE).map(&:display_id)
    else
      entity_record.config_items.limit(Cmdb::AssetAssociationConstants::MAX_ASSETS_TO_EXCLUDE).map(&:display_id)
    end
  end

  def asset_type_subtree_ids
    Cmdb::CiType.find_from_cache({ id: asset_type_id}, true).visible_subtree_ids
  end

  def service_request?
    entity_record&.is_a?(Helpdesk::Ticket) && entity_record.service_request?
  end
end
