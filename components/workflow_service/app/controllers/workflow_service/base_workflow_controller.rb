# frozen_string_literal: true
# This base class is responsible for workflow UI.
module WorkflowService
  class BaseWorkflowController < Admin::AdminController
    layout :choose_layout

    RESTRICTED_PATHS = %w(admin/alert_automators)
    private_constant :RESTRICTED_PATHS

    before_action :access_denied, if: -> { restricted_path? && (Workspace.current&.business_workspace? || User.current.business_agent?) }

    private

    # This method is used to set the layout. For workflows we are not setting the layout.
    def choose_layout
      return false
    end

    # This method is used to check if the below paths are restricted for the user.
    def restricted_path?
      RESTRICTED_PATHS.any? { |mod| request.fullpath.include?(mod) }
    end
  end
end
