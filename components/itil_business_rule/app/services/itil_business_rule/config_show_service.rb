# frozen_string_literal: true
module ItilBusinessRule
  class ConfigShowService < ApplicationService
    MODULE_NAME_TO_CLASS_MAP = {
      problem: 'ItilBusinessRule::Services::ShowBusinessRule::Problem',
      task: 'ItilBusinessRule::Services::ShowBusinessRule::Task'
    }.freeze

    def initialize(config_id:, current_module:)
      @config_id = config_id
      @current_module = current_module
    end

    def call
      if ItilBusinessRule::Constants::TASK_MODULES.include?(@current_module.to_sym)
        Object.const_get(MODULE_NAME_TO_CLASS_MAP[:task]).new(config_id: @config_id, main_module: @current_module.to_sym).config_info
      else
        Object.const_get(MODULE_NAME_TO_CLASS_MAP[@current_module.to_sym]).new(config_id: @config_id).config_info
      end
    end
  end
end
