class Catalog::CategoryBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :name, :workspace_id
  end

  view :skeleton do
    fields :position
  end

  view :public_api do
    field :parent_id, if: ->(_obj, _opts) { Account.current.itsm_category_hierarchy? } do |category|
      category.safe_send(:extract_parent_id, category.ancestry)
    end
  end

  view :central_heavy_fields do
    field :description
  end

  view :channel_api do
    include_view :associated_skeleton
    include_view :central_heavy_fields
  end

  view :central_skeleton do
    field :visibility
  end

  view :central_associations do
    association :workspace, blueprint: WorkspaceBlueprint, view: :workspace_association
  end

  view :support do
    fields :id, :workspace_id
    field :name do |category, options|
      options[:translate] ?
          category.translated_name(category_context: options.dig(:translation_contexts, category.workspace_id)) : category.name
    end
    field :root_level do |category, _options|
      !Account.current.should_show_hierarchy? || category.ancestry_depth == 0
    end
    field :depth, if: ->(_category, _options) { Account.current.should_show_hierarchy? } do |category, _options|
      category.ancestry_depth.to_i
    end
    field :hierarchy_info, if: ->(_category, _options) { Account.current.should_show_hierarchy? } do |category, options|
      {
        has_sub_category: options[:parent_ids]&.include?(category.id),
        order: category.category_hierarchy&.order
      }
    end
  end

  view :private_api do
    include_view :skeleton
    include_view :central_heavy_fields
    field :name do |category, options|
      category.translated_name(category_context: options[:category_translation_contexts][category.workspace_id])
    end
    field :hierarchy_info, if: ->(_category, _options) { Account.current.should_show_hierarchy? && _options[:category_hierarchy] } do |category, options|
      {
        has_sub_category: options[:parent_ids]&.include?(category.id),
        order: category.category_hierarchy&.order
      }
    end
  end

  view :public_api do
    include_view :skeleton
    include_view :central_heavy_fields
    field :hierarchy_info, if: ->(_category, _options) { Account.current.should_show_hierarchy? && _options[:category_hierarchy] } do |category, options|
      {
        has_sub_category: options[:parent_ids]&.include?(category.id),
        order: category.category_hierarchy&.order
      }
    end
  end

  view :config_export do
    fields :name, :description, :visibility, :position, :group_visibility, :agent_group_visibility, :ref_id
    field :parent_catalog_category_api_name do |obj|
      obj.parent&.api_name if Account.current.itsm_category_hierarchy?
    end
    field :hierarchy_order, preload: :category_hierarchy do |obj|
      obj.category_hierarchy&.order if Account.current.itsm_category_hierarchy?
    end
  end

  view :config_dependencies do
    association :parent, blueprint: InstanceManagement::EntityDependencyBlueprint
    transform InstanceManagement::DependencyTransformer
  end

  view :category_with_hierarchy do
    include_view :hierarchy_info
    include_view :category_info
  end

  view :category_info do
    fields :id, :name, :description, :visibility, :position, :global_position, :created_at,
           :updated_at, :group_visibility, :agent_group_visibility, :workspace_id
  end

  view :hierarchy_info do
    field :hierarchy_info do |obj|
      obj&.category_hierarchy&.fetch_hierarchy_info
    end
  end
end
