# frozen_string_literal: true
module GlobalOnlyModuleValidationConcern
  extend ActiveSupport::Concern

  def fetch_current_workspace
    @current_workspace ||= begin
      workspace = Account.current.global_workspace_from_cache&.make_current
      return if workspace.nil?
      cookies['current_workspace_id'] = { value: workspace.display_id, http_only: true  }
      workspace
    end
  end
end
