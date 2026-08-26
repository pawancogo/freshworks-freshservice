# frozen_string_literal: true

module SkillCore
  class SkillsetConfigsController < SkillCore::ApplicationController
    skip_before_action :build_object, :load_object
    before_action { |c| c.requires_temp_feature(:freddy_skillsets) }

    def show
      config = ::Config.ws_skillset(::Workspace.current)
      render_view(::ConfigBlueprint, config, :ok, { view: :skillset_config, root: :config })
    end

    private

    def admin_module
      true
    end

    def feature_name
      :freddy_skillsets
    end
  end
end
