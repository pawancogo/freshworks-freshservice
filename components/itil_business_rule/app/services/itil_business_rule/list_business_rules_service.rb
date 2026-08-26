# frozen_string_literal: true
module ItilBusinessRule
  class ListBusinessRulesService < ApplicationService
    def initialize(current_module:, ws_context: false, workspace: Workspace.current)
      @current_module = current_module
      @ws_context = ws_context
      @workspace = workspace
    end

    def default_scoper
      scoper
    end

    def scoper_by_position
      scoper.order_by_position
    end

    private

    def br_assoc
      @ws_context ? :ws_business_rules : :business_rules
    end

    def scoper
      @workspace.send(br_assoc).by_module(@current_module.to_sym)
    end
  end
end
