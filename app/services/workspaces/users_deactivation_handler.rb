# frozen_string_literal: true

module Workspaces
  class UsersDeactivationHandler < ApplicationService
    def initialize(workspace:)
      @workspace = workspace
    end

    def call
      return unless workspace

      deactivate_users
    end

    private

    attr_reader :workspace

    def deactivate_users
      workspace.associated_users.find_each(batch_size: ApiConstants::MAX_BULK_ITEMS) do |user|
        user.deactivate_contact!
        user.deactivate_agent!
      end
    end
  end
end
