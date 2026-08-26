  # frozen_string_literal: true

  module InstanceManagement
    module Modules
      class CatalogCategoryConfiguration < InstanceManagement::Core::Configuration
        def scoper
          if Account.current.itsm_category_hierarchy?
            categories_scoper = Workspace.current.catalog_categories.includes(:category_hierarchy)
            Catalog::Category.sort_by_ancestry(categories_scoper.arrange(order: :global_position))
          else
            Workspace.current.catalog_categories.order(:position)
          end
        end

        def import_scoper
          if Account.current.itsm_category_hierarchy?
            Workspace.current.catalog_categories.includes(:category_hierarchy).order(:position)
          else
            Workspace.current.catalog_categories.order(:position)
          end
        end

        def export(model)
          Catalog::CategoryBlueprint.render_as_hash(model, view: :config_export)
        end

        def import(category, api_name, model_hash, import_options = {})
          source_hierarchy_order = model_hash.delete(:hierarchy_order)
          parent_catalog_category_api_name = model_hash.delete(:parent_catalog_category_api_name)
          category ||= import_scoper.new(api_name: api_name)

          if Account.current.itsm_category_hierarchy?
            parent_catalog_category_id = resolve(:CatalogCategoryConfiguration, parent_catalog_category_api_name)
            validate_parent_and_raise_error(parent_catalog_category_id, category) if parent_catalog_category_id
            category.parent_id = parent_catalog_category_id
            category_hierarchy = category.category_hierarchy
            category_hierarchy = category.build_category_hierarchy unless category_hierarchy
            category_hierarchy.order = source_hierarchy_order
          end

          category.assign_attributes(model_hash)
          account_clone? ? Catalog::Category.acts_as_list_no_update { category.save! } : category.save!
          import_result(:completed , category)
        end

        private

        def validate_parent_and_raise_error(parent_catalog_category_id, category)
          parent_category = import_scoper.find(parent_catalog_category_id)
          validate_parent_max_ancestry_level(parent_category)
          validate_child_max_ancestry_level(parent_category, category) unless category.new_record?
        end

        def validate_child_max_ancestry_level(parent_category, category)
          new_base_depth = parent_category.depth + 1
          subtree_relative_depth =
           category.subtree.map { |c| c.depth - category.depth }.max + 1 || 0
          new_total_depth = new_base_depth + subtree_relative_depth
          max_hierarchy_level = Catalog::Category::CATEGORY_HIERARCHY_MAX_LEVEL
          return unless new_total_depth > max_hierarchy_level
          # need to come up with a better error message. reusing the same one which is present already for now
          raise InstanceManagement::Exceptions::ImportValidationException.new("Hierarchy level exceeded. Maximum allowed hierarchy level is #{max_hierarchy_level}.")
        end

        def validate_parent_max_ancestry_level(parent_category)
          max_hierarchy_level = Catalog::Category::CATEGORY_HIERARCHY_MAX_LEVEL
          actual_parent_level = parent_category.depth + 1 # as we has depth starting from 0
          increase_in_level_by = 1 # as we are adding a new category
          return unless actual_parent_level + increase_in_level_by > max_hierarchy_level
          # need to come up with a better error message. reusing the same one which is present already for now
          raise InstanceManagement::Exceptions::ImportValidationException.new("Hierarchy level exceeded. Maximum allowed hierarchy level is #{max_hierarchy_level}.")
        end

        def construct_hyperlink(model)
          "/ws/#{model.workspace_id}/catalog/items"
        end

        def fallback_url(workspace_id)
          "/ws/#{workspace_id}/catalog/items"
        end

        def populate_all_configuration
          scoper.each_slice(BATCH_SIZE) do |batch_records|
            first_record = batch_records.first
            next unless first_record.class.respond_to?(:bulk_populate_configuration, true)
            first_record.class.safe_send(:bulk_populate_configuration, batch_records, nil)
          end
        end
      end
    end
  end
