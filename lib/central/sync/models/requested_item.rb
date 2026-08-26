# frozen_string_literal: true

module Central::Sync::Models
  class RequestedItem < Base
    attr_reader :id, :service_request_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'catalog_requested_items',
        updated_at: 'catalog_requested_items'
      },
      in: {
        id: 'catalog_requested_items',
        service_request_id: 'catalog_requested_items',
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
      @service_request_id = args[:service_request_id]
    end

    private

    def association
      :requested_catalog_items
    end
  end
end
