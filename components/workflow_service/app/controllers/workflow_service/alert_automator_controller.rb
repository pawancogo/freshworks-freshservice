# frozen_string_literal: true
# This class is responsible for Loading Alert Workflow UI.
module WorkflowService
  class AlertAutomatorController < BaseWorkflowController
    include Va::WfAutomationDefinition
    def show
      @show_page = true
      @module_type = 'alert'
      @reader_choices = reader_choices
      render partial: 'admin/workflows/client_based/index'
    end

    def edit
      @show_page = false
      @module_type = 'alert'
      @reader_choices = reader_choices
      render partial: 'admin/workflows/client_based/index'
    end
  end
end
