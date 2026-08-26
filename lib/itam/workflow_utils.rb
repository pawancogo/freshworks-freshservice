# frozen_string_literal: true
module Itam
  class WorkflowUtils
    WF_CONDITION_ID_TO_ITAM_ENTITY = {
      associated_d42_device_ids: :devices,
      associated_d42_resource_ids: :resources,
      associated_d42_asset_ids: :assets,
      associated_d42_business_service_ids: :business_services,
      impacted_d42_business_service_ids: :impacted_business_services
    }

    WORKFLOW_ENTITY_NAME_TO_READER_CLASS = {
      asset_types: 'Itam::Services::Cmdb::AssetTypesReader',
      physical_subtypes: 'Itam::Services::Cmdb::PhysicalSubtypesReader',
      devices: 'Itam::Services::Cmdb::DevicesReader',
      resources: 'Itam::Services::Cmdb::ResourcesReader',
      assets: 'Itam::Services::Cmdb::AssetsReader',
      business_services: 'Itam::Services::Cmdb::BusinessServicesReader',
      impacted_business_services: 'Itam::Services::Cmdb::BusinessServicesReader'
    }

    class << self
      def entity_names_for_central_changes(old_ids, new_ids, entity_name)
        ids = [old_ids, new_ids].flatten.compact
        records = fetch_and_normalize_records_by_id(ids, entity_name)
        old_id_names = extract_names(records, old_ids) if old_ids.present?
        new_id_names = extract_names(records, new_ids) if new_ids.present?
        [old_id_names, new_id_names]
      end

      def entity_names_by_ids(ids, entity)
        records = fetch_and_normalize_records_by_id(ids, entity)
        records.each do |record|
          record['name'] = CGI.unescapeHTML(RailsFullSanitizer.sanitize(record['name']))
        end
        records
      end

      private

      def fetch_and_normalize_records_by_id(ids, entity_name)
        reader_class = reader_class_for_entity(entity_name)
        id_key, name_key = reader_class::KEY_NAMES[:id], reader_class::KEY_NAMES[:name]
        records = reader_class.new.filter_and_pluck(filters: {id: ids&.map(&:to_i)})
        transform_id_and_name_keys(records, id_key, name_key)
        records
      end

      def reader_class_for_entity(entity_name)
        WORKFLOW_ENTITY_NAME_TO_READER_CLASS[entity_name.to_sym].constantize
      end

      def transform_id_and_name_keys(records, id_key, name_key)
        keys_to_transform = { id_key => 'id', name_key => 'name'}
        records.each do |record|
          record.transform_keys! { |key| keys_to_transform[key] }
        end
      end

      def extract_names(records, ids)
        id_list = Array(ids)
        names = id_list.filter_map do |id|
                  name = records.find { |x| x['id'] == id.to_i }&.dig('name')
                  CGI.unescapeHTML(RailsFullSanitizer.sanitize(name)) if name.present?
                end
        # If the input is a single ID, return a single name; else, return array. Single ID is reader node central push case
        ids.is_a?(Array) ? names : names.first
      end
    end
  end
end
