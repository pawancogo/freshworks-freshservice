# frozen_string_literal: true
module Itil
  class GlobalProblemFormContext < ::FormService::FormAccess::BaseFormContext
    FORM_NAME = 'global_problem_form'.freeze
    MODULE_ID = 'global_problem'.freeze

    def form_class
      Itil::GlobalProblemForm
    end

    def get_form(account = Account.current)
      account.global_problem_form
    end

    def build_form(attributes, account)
      account.build_global_problem_form(attributes)
    end

    def form_module_key
      :global_problem_form
    end

    # can it be moved in the formaccess service itself based on whether global or workspace specific
    def workspace_id
      Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    end
  end
end
