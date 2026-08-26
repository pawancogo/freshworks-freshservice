# frozen_string_literal: true
module WorkspaceConcerns
  module DefaultWorkspaceGenerator
    extend ActiveSupport::Concern
    include FreshserviceSdk::WorkspaceStrategies::ModuleConfig

    included do
      before_validation :set_workspace_id, on: :create
    end

    class_methods do
      # This will be the association name with account.rb or workspace.rb
      # Configuration will be picked from #{Account.current.mode}_strategy.yml
      def mod(mod)
        define_method(:mod) { mod }
      end
    end

    # Setting default workspaceId for cases where locations are global
    def set_workspace_id
      return unless has_attribute?(:workspace_id) # Ensure column exists
      set_default_workspace_id
    end

    private

    def set_default_workspace_id
      if strictly_global? || (global? && !valid_workspace_id?)
        self.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      elsif strictly_local? && (workspace_id.blank? || !valid_workspace_id?)
        self.workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      end
    end

    def valid_workspace_id?
      account.workspaces_from_cache.exists?(display_id: workspace_id)
    end
  end
end
