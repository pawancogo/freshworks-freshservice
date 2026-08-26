# frozen_string_literal: true

module Onboarding
  class ApplicationController < ApiApplicationController
    include Onboarding::Engine.routes.url_helpers
    include Rails.application.routes.url_helpers

    private

    def engine_url_for
      onboarding_engine.url_for(only_path: false)
    end

    def allowed_to_access?
      return (any_workspace_privilege?(:view_all_onboarding_requests) || current_user&.onboarding_user? || current_user&.privilege?(:admin_tasks))
    end

    def any_workspace_privilege?(privilege)
      current_user&.user_workspaces(privilege).present?
    end
  end
end
