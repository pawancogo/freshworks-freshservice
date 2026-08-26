# frozen_string_literal: true

FactoryBot.define do
  factory :workspace_strategy, class: 'WorkspaceStrategy' do
    workspace_id { Workspace.current.display_id }
    strategy_type { WorkspaceStrategy.strategy_types[:workspace] }
    meta_data { {} }
    created_at { Time.zone.now }
    updated_at { Time.zone.now }
  end
end
