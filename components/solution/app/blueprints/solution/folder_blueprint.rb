# frozen_string_literal: true
class Solution::FolderBlueprint < ApplicationBlueprint
  view :skeleton do
    fields  :name, :category_id, :position, :workspace_id, :deleted
    field :visibility do |obj, options|
      (options[:root_folder] || obj).visibility
    end
    field :is_default, name: :default
    field :approval_settings, if: ->( _obj, _options ) { feature?(:solution_approvals) } do |obj, options|
      ( options[:root_folder] || obj ).approval_settings
    end
  end

  view :central_heavy_fields do
    field :description
  end

  view :central_skeleton do
    field :visibility_name
    field :root_id, if: ->(_obj, _options) { Account.current.solution_folder_hierarchy_allowed? } do |folder|
      folder.root.id
    end
    field :applicable_to_workspace_ids
    field :portal_access_mode, if: ->(_obj, _options) { Account.current.esm_multiple_portals_itsm? }, account_mode: :itsm do |folder, _options|
      folder.root.portal_access_mode
    end
  end

  view :public_api do
    excludes :default
    field :translated_name, name: :name
    field :translated_description, name: :description
    field :is_default, name: :default_folder
    field :parent_id, if: ->(_obj, _options) { Account.current.solution_folder_hierarchy_allowed? }
    field :has_subfolders, if: ->(_obj, _options) { Account.current.solution_folder_hierarchy_allowed? } do |obj, options|
      options[:has_subfolders] || obj.has_children?
    end
    field :visible_ids_for_api, name: :department_ids, if: ->(obj, options) { (options[:root_folder] || obj).check_visiblity?(:departments) }
    field :visible_ids_for_api, name: :group_ids, if: ->(obj, options) { (options[:root_folder] || obj).check_visiblity?(:groups) }
    field :visible_ids_for_api, name: :requester_group_ids, if: ->(obj, options) { (options[:root_folder] || obj).check_visiblity?(:requester_groups) }
    field :visible_ids_for_api, name: :workspace_ids, if: ->(obj, options) { (options[:root_folder] || obj).check_visiblity?(:workspaces) }
    field :applicable_to_workspace_ids, account_mode: :msp
    field :manage_by_group_ids do |folder, options|
      (options[:root_folder] || folder).manage_by_group_ids
    end
    field :portal_access_mode, if: ->(_obj, _options) { Account.current.esm_multiple_portals_itsm? }, account_mode: :itsm do |obj, options|
      (options[:root_folder] || obj.root).portal_access_mode
    end
    field :portal_ids, if: ->(_obj, _options) { Account.current.esm_multiple_portals_itsm? }, account_mode: :itsm do |obj, options|
      (options[:root_folder] || obj.root).portal_ids
    end
    field :accessible_in_portal?, name: :accessible_in_portal, if: ->(_obj, _options) { Account.current.esm_multiple_portals_itsm? }
  end

  view :private_api do
    include_view :public_api
    field :translations
    field :parent_id
    field :approval_settings, if: ->( _obj, _options) { feature?(:solution_approvals) } do |obj, options|
      (options[:root_folder] || obj).approvals_for_private_api
    end
    field :category_name do |obj, options|
      (options[:root_folder] || obj).category.name_with_default_fallback
    end
    field :category_translations, if: ->(_obj, _options) { Account.current.er_solution_soft_delete? } do |obj, options|
      (options[:root_folder] || obj).category.translations
    end
    field :subfolders_count do |folder, options|
      options[:subfolder_counts] ? options[:subfolder_counts][folder.id.to_s].to_i : folder.children.count
    end
    field :articles_count do |folder, options|
      options[:article_counts] ? options[:article_counts][folder.id].to_i : folder.primary_articles.count
    end
    field :deleted_by, name: :updated_by
  end

  view :private_api_show do
    include_view :private_api

    association :departments, default: [], name: :department_ids, blueprint: Itil::DepartmentBlueprint, view: :basic, if: ->(obj, _options) { obj.visible_to_departments? }
    association :groups, default: [], name: :group_ids, blueprint: GroupBlueprint, view: :basic, if: ->(obj, _options) { obj.visible_to_groups? }
    association :requester_groups, default: [], name: :requester_group_ids, blueprint: Itil::RequesterGroupBlueprint, view: :entity_meta_data, if: ->(obj, _options) { obj.visible_to_requester_groups? }
    association :managing_groups, default: [], name: :manage_by_group_ids, blueprint: GroupBlueprint, view: :basic
  end

  view :folders_entities do
    fields :id, :category_id, :position, :workspace_id, :parent_id
    field :translated_name, name: :name
    field :translated_description, name: :description
    field :portal_access_mode, if: ->(_obj, _options) { Account.current.esm_multiple_portals_itsm? }, account_mode: :itsm
    field :portal_ids, if: ->(_obj, _options) { Account.current.esm_multiple_portals_itsm? }, account_mode: :itsm
    field :subfolders_count do |folder, options|
      options[:subfolder_counts] ? options[:subfolder_counts][folder.id.to_s].to_i : folder.children.count
    end
    field :articles_count do |folder, options|
      options[:article_counts] ? options[:article_counts][folder.id].to_i : folder.primary_articles.count
    end
  end

  view :support do
    field :id
    field :translated_name, name: :name
  end

  view :autocomplete do
    fields :id, :name
    association :workspace, blueprint: ::WorkspaceBlueprint, view: :workspace_association, if: ->(folder, options) { options[:associate_workspace] && folder.workspace_id.present? }
  end

  view :support_subfolders do
    fields :id, :name
  end

  view :parent_path do
    fields :id, :parent_id
    field :translated_name, name: :name
  end

  view :sub_folder_details do
    fields :id, :name, :ancestry, :created_at
    field :applicable_to_workspace_ids, account_mode: :msp
  end

  view :descendants do
    association :sub_folders, blueprint: Solution::FolderBlueprint, view: :sub_folder_details do |obj|
      obj.sub_folders_fields
    end
  end

  view :support_home do
    include_view :support
    field :category_id
    association :articles, view: :support, blueprint: Solution::ArticleBlueprint do |folder, options|
      folder.published_articles.first(options[:limit])
    end
    field(:articles_count) do |folder, options|
      options[:articles_count][folder.id].to_i
    end
    association :root_children, name: :subfolders, view: :parent_path, blueprint: Solution::FolderBlueprint, if: ->(_folder, _options) { Account.current.solution_folder_hierarchy_allowed? }
    field(:sub_folders_count) do |folder, options|
      options[:subfolders_count][folder.id.to_s].to_i
    end
  end

  view :support_show do
    include_view :support
    association :category, view: :support, blueprint: Solution::CategoryBlueprint
    field(:articles) do |_, options|
      options[:articles].as_blueprint(view: :support_index)
    end
    field :subfolders_count do |folder|
      folder.children.count
    end
    field :articles_count do |folder|
      folder.published_articles.count(:all)
    end
  end

  view :support_folders_articles_show do
    fields :id
    field :translated_description, name: :description
    field :translated_name, name: :name
    association :category, view: :support, blueprint: Solution::CategoryBlueprint
    field :entities, name: :entities, view: :support_folders_entities do |_, options|
      options[:entities]
    end
  end

  view :support_folders_entities do
    field(:type) do |entity|
      entity.is_a?(Solution::Folder) ? 'folder' : 'article'
    end
    field(:name) do |entity|
      entity.is_a?(Solution::Article) ? CGI.unescapeHTML(entity.title) : entity.translated_name
    end
    field(:description) do |entity|
      entity.is_a?(Solution::Article) ? entity.clean_description : entity.translated_description
    end
    field(:external_url) do |entity|
      entity.is_a?(Solution::Article) ? entity.url : nil
    end
    field(:articles_count, if: ->(entity, _) { entity.is_a?(Solution::Folder) }) do |entity, options|
      options[:article_counts] ? options[:article_counts][entity.id].to_i : entity.primary_articles.count
    end
    field(:subfolders_count, if: ->(entity, _) { entity.is_a?(Solution::Folder) }) do |entity, options|
      options[:subfolder_counts] ? options[:subfolder_counts][entity.id.to_s].to_i : entity.children.count
    end
    fields :id, :created_at
    field :updated_at, name: :modified_at # As existing API returns this as modified_at
  end
end
