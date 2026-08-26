# frozen_string_literal: true

module Workspaces
  class SyncAssociationsHandler < ApplicationService
    def initialize(workspace_id:)
      @workspace = current_account.workspaces.find_by(display_id: workspace_id)
    end

    def call
      return unless workspace
      workspace.make_current
      sync_locations
      sync_departments
      sync_users
    end

    private

    attr_reader :workspace

    def sync_locations
      workspace.cmdb_locations.find_each(batch_size: ApiConstants::MAX_BULK_ITEMS) do |location|
        location.safe_send(:send_to_esv2)
        location.safe_send(:push_to_central_v2)
      end
    end

    def sync_departments
      workspace.departments.find_each(batch_size: ApiConstants::MAX_BULK_ITEMS) do |department|
        department.safe_send(:send_to_esv2)
        department.safe_send(:push_to_central_v2)
      end
    end

    def sync_users
      workspace.users.find_each(batch_size: ApiConstants::MAX_BULK_ITEMS) do |user|
        user.safe_send(:send_to_esv2)
        user.safe_send(:push_to_central_v2)
      end
    end
  end
end
