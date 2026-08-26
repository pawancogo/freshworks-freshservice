# frozen_string_literal: true

module Workspaces
  class DeactivationHandler < ApplicationService
    def initialize(workspace_id:)
      @workspace = current_account.workspaces.find_by(display_id: workspace_id)
    end

    def call
      return unless workspace

      workspace.make_current
      unlink_announcements
      deactivate_users
    end

    private

    attr_reader :workspace

    def unlink_announcements
      UnlinkAnnouncementsService.call(workspace: workspace)
    end

    def deactivate_users
      UsersDeactivationHandler.call(workspace: workspace)
    end
  end
end
