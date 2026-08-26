# frozen_string_literal: true

module Catalog
  class CategoryHierarchy < ApplicationRecord
    include ::CatalogConcerns::CategoryHierarchicalInfo
    include Cache::Memcache::Catalog::Category

    self.table_name = 'catalog_category_hierarchy'
    self.primary_key = :id

    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :catalog_category_hierarchies
    belongs_to :category, class_name: 'Catalog::Category'
  end
end
