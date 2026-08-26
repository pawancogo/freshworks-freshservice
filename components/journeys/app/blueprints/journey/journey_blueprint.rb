# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
class Journey::JourneyBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :id, :account_id, :title, :group_id, :owner_id, :requester_id, :requested_for_id, :status,
      :workspace_id, :display_id, :human_display_id, :created_at, :assigned_activities, :journey_config_id,
      :journey_id, :version, :journey_type_id, :updated_at, :additional_info
  end

  view :polymorphic_associated_skeleton_extended do
    include_view :polymorphic_associated_skeleton
  end

  view :requester_timeline do
    fields :id, :display_id, :human_display_id, :title, :status, :workspace_id
    fields :created_at, :updated_at
    association :requester, blueprint: UserBlueprint, view: :basic, default: nil
    association :owner, blueprint: UserBlueprint, view: :basic, default: nil
  end
end
