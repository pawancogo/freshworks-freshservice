# frozen_string_literal: true

module Itam
  class ServiceRequestFulfillmentsDelegator < BaseDelegator
    attr_reader :catalog_requested_item

    def initialize(requested_item_id)
      @requested_item_id = requested_item_id
    end

    validate :validate_requested_item
    validate :validate_fulfillment_option_modification, if: -> { errors[:requested_item_id].blank? }

    private

    def requested_items_scoper
      workspace_display_ids = User.current.user_workspace_ids(:manage_tickets)
      Catalog::RequestedItem.joins(:item).where('catalog_items.workspace_id' => workspace_display_ids)
    end

    def validate_requested_item
      @catalog_requested_item = requested_items_scoper.find_by('catalog_requested_items.id' => @requested_item_id)
      errors.add(:requested_item_id, 'Invalid requested item id') if @catalog_requested_item.blank?
    end

    def validate_fulfillment_option_modification
      @catalog_item = Catalog::Item.find_by(id: @catalog_requested_item.item_id)
      errors.add(:catalog_item_id, 'Service Item has been modified') if @catalog_item&.item_type != @catalog_requested_item.item_type
    end
  end
end
