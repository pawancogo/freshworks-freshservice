# frozen_string_literal: true
module Itam
  module Cmdb
    class AssociatedInventoryAndServicesCentralFieldsService
      attr_reader :requestable_id, :requestable_type, :is_loaner_sr
      CI_CENTRAL_FIELDS = %i(itam_managed_by_groups itam_managed_bys itam_assets_types itam_devices_types itam_device_physicalsubtypes itam_device_virtualsubtypes itam_resources_types itam_assets itam_devices itam_resources itam_services_managed_by_groups itam_services_managed_bys itam_business_services_types itam_business_services)

      def initialize(requestable_id, requestable_type, is_loaner_sr = false)
        @requestable_id = requestable_id
        @requestable_type = requestable_type
        @is_loaner_sr = is_loaner_sr
      end

      def call
        advanced_itam_cis
      end

      private

      def advanced_itam_cis
        details = empty_details
        return details unless Account.current.itam_powered_from_device42?
        Account.current.cmdb_requests.where(requestable_id: get_requestable_id, requestable_type: get_requestable_type).find_in_batches(batch_size: 1000) do |requests|
          items_hash = requests.group_by(&:item_type).transform_values { |request| request.map(&:item_id) }.transform_keys { |k| Itam::Cmdb::Request::ITEM_TYPE_BY_ID[k] }
          cis = Itam::Services::Cmdb::ConfigItemsReader.new.list(items_hash, %w(id device_id asset_id businessapp_id agent_id group_id type_id physicalsubtype_id virtualsubtype_id application_type_id))
          construct_itam_config_items_hash(details, cis.with_indifferent_access)
        end
        details
      end

      def empty_details
        CI_CENTRAL_FIELDS.index_with { [] }
      end

      def construct_itam_config_items_hash(details, response)
        Itam::Cmdb::Request::ITEM_TYPE.each_key do |ci_category|
          ci_response_arr = response[ci_category]
          next if ci_response_arr.blank?
          ci_response_arr.each do |response|
            add_common_itam_config_item_details(details, response, ci_category)
            add_device_details(details, response) if ci_category == :devices
            add_config_item_managed_by_details(details, response, ci_category)
          end
        end
      end

      def add_common_itam_config_item_details(details_hash, response, ci_category)
        details_hash["itam_#{ci_category}".to_sym] << response[Itam::Constants::ID_FIELDS_BY_CONFIG_ITEM_TYPES[ci_category].to_sym]
        details_hash["itam_#{ci_category}_types".to_sym] << response[Itam::Constants::TYPE_ID_FIELDS_BY_CONFIG_ITEM_TYPES[ci_category].to_sym] if response[Itam::Constants::TYPE_ID_FIELDS_BY_CONFIG_ITEM_TYPES[ci_category].to_sym].present?
      end

      def add_device_details(details_hash, response)
        details_hash[:itam_device_physicalsubtypes] << response[:physicalsubtype_id] if response[:physicalsubtype_id].present?
        details_hash[:itam_device_virtualsubtypes] << response[:virtualsubtype_id] if response[:virtualsubtype_id].present?
      end

      def add_config_item_managed_by_details(details_hash, response, ci_category)
        if ci_category == :business_services
          details_hash[:itam_services_managed_bys] << response[:agent_id] if response[:agent_id].present?
          details_hash[:itam_services_managed_by_groups] << response[:group_id] if response[:group_id].present?
        else
          details_hash[:itam_managed_bys] << response[:agent_id] if response[:agent_id].present?
          details_hash[:itam_managed_by_groups] << response[:group_id] if response[:group_id].present?
        end
      end

      def get_requestable_type
        if requestable_type == :change
          'Itil::Change'
        elsif is_loaner_sr
          'Catalog::RequestedItem'
        else
          'Helpdesk::Ticket'
        end
      end

      def get_requestable_id
        if is_loaner_sr
          # For loaner SR, get the RequestedItem IDs associated with this ticket
          Account.current.requested_catalog_items.find_by(service_request_id: requestable_id).id
        else
          # For non-loaner cases, use the requestable_id directly
          requestable_id
        end
      end
    end
  end
end
