# frozen_string_literal: true
module ItilBusinessRule
  class ConfigsSaveService < ApplicationService
    MODULE_NAME_TO_CLASS_MAP = {
      create: 'ItilBusinessRule::Services::SaveBusinessRule::Create',
      update: 'ItilBusinessRule::Services::SaveBusinessRule::Update',
      toggle_state: 'ItilBusinessRule::Services::SaveBusinessRule::ToggleState'
    }.freeze

    def initialize(params:, action:, config_id: nil)
      @params = params
      @action = action
      @config_id = config_id
    end

    def call
      Object.const_get(MODULE_NAME_TO_CLASS_MAP[@action.to_sym]).call(params: @params, config_id: @config_id)
    end
  end
end
