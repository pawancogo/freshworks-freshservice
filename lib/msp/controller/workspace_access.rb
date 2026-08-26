# frozen_string_literal: true

module Msp
  module Controller
    # This module is used to verify the workspace access for the controllers.
    # This is mainly used for routes that are available in multiple verticals,
    # but it is scoped differently in each mode. Eg: global in MSP, local in ITSM
    # For routes which are exclusive to a mode, FreshserviceSdk::Msp::RoutingConstraint must be used
    #
    # Example:
    # class TagsController < AdminController
    #   verify_workspace_access! mod: :tags
    # end
    #
    # This will render the access denied page if the workspace is not accessible
    # based on the configurations in strategies yaml
    #
    # The controller callback options are also supported
    # Example:
    # class TagsController < AdminController
    #  verify_workspace_access! mod: :tags, only: [:index]
    # end
    #
    # Note: This will also return access denied if the workspace is not set
    module WorkspaceAccess
      extend ActiveSupport::Concern

      module ClassMethods
        def verify_workspace_access!(mod:, **options)
          before_action(options) do
            next render_404 if Account.current && WorkspaceStrategies::Helpers::Workspace.fetch('blocked_workspace?', mod)
            access_denied unless Workspace.current && WorkspaceStrategies::Visible.new(module_type: mod, workspace: Workspace.current).call
          end
        end
      end
    end
  end
end
