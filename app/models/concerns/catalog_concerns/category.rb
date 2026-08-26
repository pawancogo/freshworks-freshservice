# frozen_string_literal: true
module CatalogConcerns
  module Category
    extend ActiveSupport::Concern

    included do
      include Catalog::CategoryConfigHelper
      validate :validate_ancestry_depth, on: [:create, :update], if: -> { Account.current.itsm_category_hierarchy? }
    end

    def validate_ancestry_depth
      return unless depth >= catalog_hierarchy_max_level
      errors.add(:base, I18n.t('catalog.category.max_level_reached', category_max_level: catalog_hierarchy_max_level))
    end
  end
end
