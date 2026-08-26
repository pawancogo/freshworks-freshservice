# frozen_string_literal: true

module WorkspaceStrategies
  # The Visible class determines the visibility of a module based on the workspace mode.
  class Visible
    include FreshserviceSdk::WorkspaceStrategies::ModuleConfig

    # Initializes a new instance of the Visible class.
    #
    # @param module_type [String, Symbol] The type of the module.
    # @param workspace [Object] The workspace object, which can be nil.
    def initialize(module_type:, workspace:)
      @mod = module_type.to_sym
      @workspace = workspace
    end

    # Determines whether the module is visible based on the workspace mode.
    #
    # @return [Boolean] True if the module is visible, false otherwise.
    #
    # The visibility rules are:
    # - If the workspace is in single workspace mode and workspace is default, return true.
    # - If the module is global and the workspace is global, return true.
    # - If the module is global and the workspace is local, return false.
    # - If the module is local and the workspace is local, return true.
    # - If the module is local and the workspace is global, return false.
    def call
      (Workspace.single_workspace_mode && workspace.default_workspace?) || (global? && workspace.global_workspace?) || (local? && !workspace.global_workspace?)
    end

    private

    attr_reader :mod, :workspace
  end
end
