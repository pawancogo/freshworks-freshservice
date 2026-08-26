# frozen_string_literal: true

module Contacts
  class FetchService < ApplicationService
    def initialize(workspace_id:)
      @workspace = current_account.workspaces_from_cache_by_display_ids[workspace_id.to_i]
    end

    def call
      WorkspaceStrategies::Scoper::Base.new(mod: :associated_users, workspace: workspace, runtime_scope: runtime_scope).call.contacts.visible.where(user_role: [nil, User::USER_TYPE_CODE[:system_user]])
    end

    private

    attr_reader :workspace

    # When the workspace is global, calling runtime scope with account_scope, to fetch all contacts across all workspaces.
    # When the workspace is local, calling runtime scope with nil, to fetch depending on the module scope and the passed workspace.
    def runtime_scope
      workspace.global? ? :account : nil
    end
  end
end
