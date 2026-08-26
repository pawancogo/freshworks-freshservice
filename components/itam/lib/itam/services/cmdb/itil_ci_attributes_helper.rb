# frozen_string_literal: true
module Itam
  module Services
    module Cmdb
      class ItilCiAttributesHelper < ApplicationService
        def self.populate_itil_ci_attributes(target_hash, item)
          grouped_requests = item.cmdb_requests.group_by(&:item_type)
          target_hash[:asset_ids] = (grouped_requests[Itam::Cmdb::Request::ITEM_TYPE[:assets]] || []).map(&:item_id)
          target_hash[:businessapp_ids] = (grouped_requests[Itam::Cmdb::Request::ITEM_TYPE[:business_services]] || []).map(&:item_id)
          target_hash[:device_ids] = (grouped_requests[Itam::Cmdb::Request::ITEM_TYPE[:devices]] || []).map(&:item_id)
          target_hash[:resource_ids] = (grouped_requests[Itam::Cmdb::Request::ITEM_TYPE[:resources]] || []).map(&:item_id)
        end

        def self.map_flat_entity_keys_to_itam_cmdb_requests!(params_subhash)
          flat_entity_keys = ::Itam::Constants::ALLOWED_ITAM_QUERY_FIELD_NAMES
          return unless flat_entity_keys.any? { |k| params_subhash.key?(k) || params_subhash.key?(k.to_sym) }
          params_subhash[:device42_cmdb_requests_attributes] ||= {}
          flat_entity_keys.each do |key|
            value = params_subhash.delete(key) || params_subhash.delete(key.to_sym)
            params_subhash[:device42_cmdb_requests_attributes][key] = value if value.present?
          end
        end
      end
    end
  end
end
