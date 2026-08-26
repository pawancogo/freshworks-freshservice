# frozen_string_literal: true
module Asset
  class AssignmentHistoryBlueprint < ApplicationBlueprint
    view :skeleton do
      fields :id, :assigned_on, :created_at, :updated_at, :assigned_by, :assigned_by_name, :unassigned_by, :unassigned_by_name
      field :assigned_by_source_name, name: :assigned_by_source
      field :unassigned_by_source_name, name: :unassigned_by_source
    end

    view :associated_asset_skeleton do
      include_view :skeleton
      fields :user_id, :user_name
    end

    view :associated_user_skeleton do
      include_view :skeleton
      fields :asset_name, :managed_by_name, :managed_by_id
      field :asset_display_id, name: :asset_id
    end

    view :public_asset_assignment_history do
      include_view :associated_asset_skeleton
      field :assigned_till, name: :unassigned_on
    end

    view :public_user_assignment_history do
      include_view :associated_user_skeleton
      field :assigned_till, name: :unassigned_on
    end

    view :private_asset_assignment_history do
      include_view :associated_asset_skeleton
      fields :user_avatar_url, :assigned_till
    end

    view :private_user_assignment_history do
      include_view :associated_user_skeleton
      fields :assigned_till
    end
  end
end
