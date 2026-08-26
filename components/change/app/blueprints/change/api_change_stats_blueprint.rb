class Change::ApiChangeStatsBlueprint < ApplicationBlueprint

  view :associated_skeleton do
  	excludes :id, :created_at, :updated_at
    fields :closed_at, :planning_at, :assigned_at, :approval_at, :pending_release_at, :pending_review_at,
      :resolution_time_by_bhrs
  end

  view :private_change_show do
    field :change_id
    field :closed_at, if: -> (state, _options) { state.change.sla_service.sla_enabled_for_self? }
    field :sla_timer_stopped_at, name: :stopped_since, if: -> (state, _options) { state.change.sla_service.sla_enabled_for_self? }
  end
end
