# frozen_string_literal: true

require_relative 'd42_purchase_order_builder/data_generators_helper'
require_relative 'd42_purchase_order_builder/item_builders_helper'
require_relative 'd42_purchase_order_builder/purchase_order_defaults_helper'

module PurchaseOrderTestHelper
  class D42PurchaseOrderBuilder
    include DataGeneratorsHelper
    include ItemBuildersHelper
    include PurchaseOrderDefaultsHelper
    attr_reader :purchase_order

    def initialize(account)
      @account = account
      @purchase_order = nil
      @items = []
      @associations = []
      @hardware_models = []
      @part_models = []
      @software_components = []
      @others = []
      @devices = []
      @parts = []
    end

    def create_purchase_order(options = {})
      purchase_order_data = generate_purchase_order(options)

      # Convert purchase_items to items_attributes for model creation
      if purchase_order_data[:purchase_items]
        purchase_order_data[:items_attributes] = convert_api_items_to_model_format(purchase_order_data[:purchase_items])
        purchase_order_data.delete(:purchase_items)
      end

      # Add required fields for direct model creation
      purchase_order_data[:status_id] = options[:status_id] || [10, 20, 30, 40].sample
      purchase_order_data[:user_id] = options[:user_id] || User.current&.id || 1
      purchase_order_data[:account_id] = @account.id
      purchase_order_data[:workspace_id] = options[:workspace_id] || Workspace.current&.display_id || 1
      @purchase_order = Pom::PurchaseOrder.new(purchase_order_data)

      # Override push_to_central_v2? to skip CentralService callbacks during testing
      @purchase_order.define_singleton_method(:push_to_central_v2?) { false }

      @purchase_order.save!(validate: false)

      if purchase_order_data[:status_id] != 20
        @purchase_order.status_id = purchase_order_data[:status_id]
        @purchase_order.save!(validate: false)
      end

      self
    end

    def generate_purchase_order(options = {})
      defaults = purchase_order_defaults
      config = defaults.merge(options)
      build_purchase_order_hash(config, options)
    end

    def add_hardware_model(options = {})
      hardware_model_data = generate_hardware_model(options)
      @hardware_models << hardware_model_data
      @items << @purchase_order.items.create!(hardware_model_data)
      self
    end

    def add_part_model(options = {})
      part_model_data = generate_part_model(options)
      @part_models << part_model_data
      @items << @purchase_order.items.create!(part_model_data)
      self
    end

    def add_software_component(options = {})
      software_component_data = generate_software_component(options)
      @software_components << software_component_data
      @items << @purchase_order.items.create!(software_component_data)
      self
    end

    def add_other_item(options = {})
      other_item_data = generate_other_item(options)
      @others << other_item_data
      @items << @purchase_order.items.create!(other_item_data)
      self
    end

    def associate_device(options = {})
      device_data = generate_device(options)
      @devices << device_data

      association_attributes = {
        item_id: device_data[:device_id],
        module_id: Pom::PurchaseOrderAssociation::MODULE_TYPES[:device]
      }

      @associations << @purchase_order.purchase_order_devices.create!(association_attributes)
      self
    end

    def associate_part(options = {})
      part_data = generate_part(options)
      @parts << part_data

      association_attributes = {
        item_id: part_data[:part_id],
        module_id: Pom::PurchaseOrderAssociation::MODULE_TYPES[:part]
      }

      @associations << @purchase_order.purchase_order_parts.create!(association_attributes)
      self
    end

    def build
      build_result_hash
    end

    private

    def convert_api_items_to_model_format(api_items)
      api_items.map do |api_item|
        {
          name: api_item[:item_name],
          item_type_id: api_item[:item_type],
          item_id: api_item[:item_id],
          description: api_item[:description],
          cost: api_item[:cost],
          ordered: api_item[:quantity],
          tax: api_item[:tax_percentage],
          account: @account
        }
      end
    end

    def build_result_hash
      build_core_result.merge(build_collections_result)
    end

    def build_core_result
      {
        purchase_order: @purchase_order,
        items: @items,
        associations: @associations,
        total_items: @items.count,
        total_associations: @associations.count
      }
    end

    def build_collections_result
      {
        hardware_models: @hardware_models,
        part_models: @part_models,
        software_components: @software_components,
        others: @others,
        devices: @devices,
        parts: @parts
      }
    end
  end
end
