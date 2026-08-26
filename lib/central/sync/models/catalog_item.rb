# frozen_string_literal: true

module Central::Sync::Models
  class CatalogItem < Base
    attr_reader :display_id, :visibility

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'catalog_items',
        updated_at: 'catalog_items'
      },
      in: {
        display_id: 'catalog_items',
        id: 'catalog_items'
      },
      equals: {
        visibility: 'catalog_items'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @display_id = args[:display_id]
      @visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[args[:status].to_sym] if args[:status].present?
    end

    private

    def association
      :catalog_items
    end
  end
end
