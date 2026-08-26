# frozen_string_literal: true

module Channel
  class AssociationsCheckService < ApplicationService
    def initialize(type:, type_id:)
      @type = type.to_i
      @type_ids = Array(type_id).map(&:to_i)
    end

    def call
      case @type
      when ::Itam::Constants::ENTITY_TYPES[:vendor]
        check_vendor_associations
      when ::Itam::Constants::ENTITY_TYPES[:software_component]
        check_software_component_associations
      when ::Itam::Constants::ENTITY_TYPES[:hardware_model]
        check_hardware_model_associations
      when ::Itam::Constants::ENTITY_TYPES[:physical_subtype]
        check_physical_subtype_associations
      else
        { error: 'Invalid entity type' }
      end
    end

    private

    def check_vendor_associations
      purchase_orders_count = Pom::PurchaseOrder.where(d42_vendor_id: @type_ids).count
      contracts_count = Cmdb::Contract.where(d42_vendor_id: @type_ids).count

      {
        purchase_orders: purchase_orders_count,
        contracts: contracts_count,
        service_items: 0
      }
    end

    def check_software_component_associations
      contracts_count = Cmdb::Contract.where(d42_application_id: @type_ids).count
      type_id_strings = @type_ids.map(&:to_s)
      service_items_count = Catalog::Item.where("JSON_UNQUOTE(JSON_EXTRACT(configs, '$.software_component_id')) IN (?)", type_id_strings).count

      {
        purchase_orders: 0,
        contracts: contracts_count,
        service_items: service_items_count
      }
    end

    def check_hardware_model_associations
      type_id_strings = @type_ids.map(&:to_s)
      service_items_count = Catalog::Item.where("JSON_UNQUOTE(JSON_EXTRACT(configs, '$.hardware_model_id')) IN (?)", type_id_strings).count

      {
        purchase_orders: 0,
        contracts: 0,
        service_items: service_items_count
      }
    end

    def check_physical_subtype_associations
      type_id_strings = @type_ids.map(&:to_s)
      service_items_count = Catalog::Item.where("JSON_UNQUOTE(JSON_EXTRACT(configs, '$.physicalsubtype_id')) IN (?)", type_id_strings).count

      {
        purchase_orders: 0,
        contracts: 0,
        service_items: service_items_count
      }
    end
  end
end
