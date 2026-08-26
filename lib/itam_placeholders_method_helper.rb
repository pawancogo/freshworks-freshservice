# frozen_string_literal: true
module ItamPlaceholdersMethodHelper
  def associated_inventory_asset_ids
    @source.device42_cmdb_requests.where(item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: [Itam::Cmdb::Request::ADDED_BY[:user], Itam::Cmdb::Request::ADDED_BY[:alert_management]]).pluck(:item_id).join(', ')
  end

  def associated_inventory_asset_names
    itam_entity_names_by_ids(associated_inventory_asset_ids, :assets)
  end

  def associated_inventory_device_ids
    @source.device42_cmdb_requests.where(item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices], added_by: [Itam::Cmdb::Request::ADDED_BY[:user], Itam::Cmdb::Request::ADDED_BY[:alert_management]]).pluck(:item_id).join(', ')
  end

  def associated_inventory_device_names
    itam_entity_names_by_ids(associated_inventory_device_ids, :devices)
  end

  def associated_inventory_resource_ids
    @source.device42_cmdb_requests.where(item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources], added_by: [Itam::Cmdb::Request::ADDED_BY[:user], Itam::Cmdb::Request::ADDED_BY[:alert_management]]).pluck(:item_id).join(', ')
  end

  def associated_inventory_resource_names
    itam_entity_names_by_ids(associated_inventory_resource_ids, :resources)
  end

  def associated_business_service_ids
    @source.device42_cmdb_requests.where(item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: [Itam::Cmdb::Request::ADDED_BY[:user], Itam::Cmdb::Request::ADDED_BY[:alert_management]]).pluck(:item_id).join(', ')
  end

  def associated_business_service_names
    itam_entity_names_by_ids(associated_business_service_ids, :business_services)
  end

  def impacted_business_service_ids
    @source.device42_cmdb_requests.where(item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser]).pluck(:item_id).join(', ')
  end

  def impacted_business_service_names
    itam_entity_names_by_ids(impacted_business_service_ids, :impacted_business_services)
  end

  private

  def itam_entity_names_by_ids(ids, entity)
    id_and_names = Itam::WorkflowUtils.entity_names_by_ids(ids.split(', '), entity)
    id_and_names.map { |id_name_hsh| id_name_hsh['name'] }.join(', ')
  end
end
