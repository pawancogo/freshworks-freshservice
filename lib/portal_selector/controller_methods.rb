# frozen_string_literal: true

module PortalSelector
  module ControllerMethods
    extend ActiveSupport::Concern

    private

    def current_portal_selection
      { strategy: :current, current_portal: current_portal }
    end

    def strict_portal_selection(access_error_i18n_key = nil)
      { strategy: :current_only, current_portal: current_portal, access_error_i18n_key: access_error_i18n_key }
    end

    def workspace_portal_selection(workspace: nil, workspace_id: nil)
      { strategy: :workspace, workspace: workspace, workspace_id: workspace_id }
    end
  end
end
