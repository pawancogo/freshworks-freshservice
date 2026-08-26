# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ExecutorConfigs
      class FormFactory
        MODULE_NAME_TO_CLASS_MAP = {
          edit_form: 'ItilBusinessRule::Services::ExecutorConfigs::Forms::EditForm',
          new_form: 'ItilBusinessRule::Services::ExecutorConfigs::Forms::NewForm'
        }

        def self.build(params)
          form_type = params[:form_type]
          Object.const_get(MODULE_NAME_TO_CLASS_MAP[form_type]).new(params: params, current_workspace: Workspace.current)
        end
      end
    end
  end
end
