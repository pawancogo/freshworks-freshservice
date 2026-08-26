# frozen_string_literal: true

module Dashboard
  class BoardBlueprint < ApplicationBlueprint
    view :associated_skeleton do
      fields :id, :is_shared, :user_id
      field :translated_name, name: :name
    end

    view :dashboard_details do
      include_view :associated_skeleton
      excludes :user_id
      field :updated_at
      field :updated_by, name: :updated_by_id
      # TODO: remove last_modified_since once ember dashboard goes GA - [FS-44179]
      field :last_modified_since do |obj|
        obj.updated_at.to_i
      end
      field :loaded_at do |obj|
        obj.updated_at.to_i
      end
      field :visibility do |obj|
        if obj.is_shared && obj.accessible
          visibility_hash = { group_id: obj.accessible.group_id, visibility: obj.accessible.visibility }
          visibility_hash[:workspace_id] = obj.accessible.workspace_id if Workspace.multi_workspace_mode?
          visibility_hash
        end
      end
      association :widgets, blueprint: Dashboard::WidgetBlueprint, view: :widget_details_view
    end

    view :more_info do
      field :last_modified_since do |obj|
        (obj.updated_at > obj.accessible.updated_at) ? obj.updated_at : obj.accessible.updated_at
      end
      field :id do |obj|
        obj.updated_by_user.id
      end
      field :name do |obj|
        obj.updated_by_user.deactivated_name_without_suffix_name
      end
      field :email do |obj|
        obj.updated_by_user.email
      end
      field :avatar_url do |obj|
        obj.updated_by_user.avatar_url
      end
    end
  end
end
