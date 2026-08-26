# frozen_string_literal: true
module Pom
  class PurchaseOrderDevicesController < ::Pom::PurchaseOrderAssociationsController
    def create
      po_item = model_po_line(params[:hardware_model_id].to_i, :hardware_model)
      return unless po_item

      ::ActiveRecord::Base.transaction do
        po_item.update!(added_to_inventory: po_item.added_to_inventory + params[:item_ids].size)
        ::Pom::PurchaseOrderAssociation.create!(create_params(::Pom::PurchaseOrderAssociation::MODULE_TYPES[type_name]))
      end

      @items = scoper
      render_association({ view: blueprint_name, root: root_name }, 201)
    end

    def index
      load_objects
      render_association({ view: blueprint_name, root: root_name }, :ok)
    end

    def destroy
      return unless valid_destroy_params?
      return unless (po_item = find_po_item)
      return unless sufficient_inventory?(po_item)

      perform_destroy_operation(po_item)
      head :no_content
    end

    private

    def blueprint_name
      :device_public_api_index
    end

    def root_name
      :devices
    end

    def type_name
      :device
    end

    def scoper
      item_ids = @purchase_order.purchase_order_devices.map(&:item_id)
      return [] if item_ids.empty?

      filters = { id: item_ids }
      filters['hardware.id'] = params[:hardware_model_id].to_i if params[:hardware_model_id].present?

      ::Pom::PurchaseOrderAssociation::ASSOC_CLASS_NAMES[type_name].constantize.filter(
        filters: filters
      )
    end

    def validate_params
      return if action.eql?(:index)
      params[cname] = params[cname].merge({ hardware_model_id: params[:hardware_model_id] })
      params[cname] = params[cname].permit([:hardware_model_id, :device_ids])
      super
    end

    def validate_filter_params(additional_fields = [])
      super(%w[hardware_model_id])
    end

    def valid_destroy_params?
      params[:hardware_model_id].present? && params[:item_ids].present?
    end
  end
end
