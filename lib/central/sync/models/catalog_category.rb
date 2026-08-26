# frozen_string_literal: true

module Central::Sync::Models
  class CatalogCategory < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'catalog_categories',
            updated_at: 'catalog_categories'
        },
        in: {
            id: 'catalog_categories'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :catalog_categories
    end
  end
end
