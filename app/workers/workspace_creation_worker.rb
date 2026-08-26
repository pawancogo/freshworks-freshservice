# frozen_string_literal: true
class WorkspaceCreationWorker < BaseWorker
  include RolesConcern
  sidekiq_options queue: :create_workspace

  def perform(args)
    add_privileges_to_roles
  end
end
