# frozen_string_literal: true
module Itil
  class WorkspaceProblemFormContext < ::FormService::FormAccess::BaseFormContext
    FORM_NAME = 'workspace_problem_form'.freeze
    MODULE_ID = 'workspace_problem'.freeze

    def form_class
      Itil::WorkspaceProblemForm
    end

    def get_form(workspace = Workspace.current)
      workspace.workspace_problem_form
    end

    def build_form(attributes, workspace)
      workspace.build_workspace_problem_form(attributes)
    end

    def form_module_key
      :local_workspace_problem_form
    end

    # can it be moved in the formaccess service itself based on whether global or workspace specific
    # should it be named as display_id instead of workspace_id ? or should we used actual id instead of display_id
    def workspace_id
      # need to see if workspace.current will be set here or not
      Workspace.current&.display_id
    end
  end
end
