# frozen_string_literal: true
module Cache
  module Memcache
    module Catalog
      module Category
        FIELD_INSTANCE_VARIABLES = ['@ws_catalog_hierarchy_info', '@ws_category_mapping_cache']

        def category_mapping_cache
          memoize_results("@ws_category_mapping_cache") do
            key = ws_cached_key(:ws_category_mapping_cache)
            MemcacheKeys.fetch(key) do
              ::Workspace.current.catalog_categories.pluck(:id, :name).to_h
            end
          end
        end

        def category_hierarchy_info_from_cache
          memoize_results("@ws_catalog_hierarchy_info") do
            key = ws_cached_key(:ws_catalog_hierarchy_info)
            MemcacheKeys.fetch(key) do
              extract_category_hierarchy_info
            end
          end
        end

        def memoize_results(key)
          return instance_variable_get(key) if instance_variable_defined?(key)
          instance_variable_set key, yield
        end

        def clear_catalog_hierarchy_cache
          clear_category_mapping_cache
          clear_category_hierarchy_info_from_cache
        end

        def clear_category_hierarchy_info_from_cache
          account_id = ::Account.current.id
          ::Workspace.where(account_id: account_id).ids.each do |workspace_id|
            key = MemcacheKeys.multi_key(:ws_catalog_hierarchy_info, account_id, workspace_id)
            MemcacheKeys.delete_from_cache(key)
          end
        end

        def clear_category_mapping_cache
          key = ws_cached_key(:ws_category_mapping_cache)
          MemcacheKeys.delete_from_cache(key)
        end

        private

        def ws_cached_key(key)
          MemcacheKeys.multi_key(key, ::Account.current.id, ::Workspace.current&.id || ::Workspace.primary_workspace.id)
        end

        def extract_category_hierarchy_info
          ::Workspace.current.catalog_categories.find_each.map do |category|
            ancestor_names = category.ancestry.to_s.split('/').map { |ancestor_id| category_mapping_cache[ancestor_id.to_i] }
            {
              id: category.id,
              name: category.name,
              hierarchy:  ancestor_names + [category.name],
              level: category.ancestry.nil? ? 1 : category.ancestry.split('/').count + 1
             }
          end
        end
      end
    end
  end
end
