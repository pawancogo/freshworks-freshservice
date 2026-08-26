# frozen_string_literal: true
module ServiceBot
  module Slack
    class WorkspaceBlueprint < ApplicationBlueprint
      view :workspaces do
        field :remote_integratable_id, name: :id
        field :workspace_name, name: :name
      end

      view :app_configs do
        include_view :workspaces
        fields :upgrade_available, :customize_url, :feature_configs
      end
    end
  end
end
