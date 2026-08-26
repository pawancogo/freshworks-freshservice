# frozen_string_literal: true

module Workspaces
  class UnlinkAnnouncementsService < ApplicationService
    def initialize(workspace:)
      @workspace = workspace
    end

    def call
      return unless @workspace

      @workspace.itil_item_access_mappings.in_batches(of: ApiConstants::MAX_BULK_ITEMS) do |mappings|
        mappings.delete_all
      end
    end
  end
end
