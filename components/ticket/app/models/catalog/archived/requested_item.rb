# frozen_string_literal: true

module Catalog
  class Archived::RequestedItem < Catalog::RequestedItem
    def push_to_central_v2(params = nil)
      return super(params) if params
      params = collect_properties_v2
      central_params = params
      if params[:central_operation].eql?(:destroy)
        remove_es_document
        central_params = params.merge!(
          archived: false,
          payload_type: 'archived_requested_item_destroy',
          parent_class_name: 'Catalog::RequestedItem'
        )
      end
      if params[:central_operation].eql?(:update)
        central_params = params.merge!(
          archived: true,
          payload_type: 'archived_requested_item_create',
          parent_class_name: 'Catalog::RequestedItem'
        )
      end
      super(central_params)
    end

    def push_unarchived_central_payload
      params = collect_properties_v2
      central_params = params.merge!(
        archived: false,
        payload_type: 'archived_requested_item_destroy',
        parent_class_name: 'Catalog::RequestedItem'
      )
      push_to_central_v2(central_params)
    end
  end
end
