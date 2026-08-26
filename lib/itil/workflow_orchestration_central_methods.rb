# frozen_string_literal: true
module Itil
  module WorkflowOrchestrationCentralMethods
    include Itil::WorkflowNodeCentralMethods
    include Marketplace::ApiActions

    def build_orchestration_changes(node_changes)
      @old_changes = node_changes.dig(0) || {}
      @new_changes = node_changes.dig(1) || {}
      old_app_name = app_action_name(@old_changes[:app_name], @old_changes.dig(:value)) if @old_changes[:app_name].present? && @old_changes[:value].present?
      new_app_name = app_action_name(@new_changes[:app_name], @new_changes.dig(:value)) if @new_changes[:app_name].present? && @new_changes[:value].present?
      changes = {}
      changes[:config_name] = [@old_changes.dig(:orch_configs), @new_changes.dig(:orch_configs)] if @old_changes.dig(:orch_configs) != @new_changes.dig(:orch_configs)
      changes[:app_action] = [old_app_name, new_app_name] if @old_changes.dig(:value) != @new_changes.dig(:value)
      changes[:app_name] = [app_display_name(@old_changes.dig(:app_name)), app_display_name(@new_changes.dig(:app_name))] if @old_changes.dig(:app_name) != @new_changes.dig(:app_name)
      changes[:osr_config_name] = [@old_changes.dig(:osr_config, :name), @new_changes.dig(:osr_config, :name)] if @old_changes.dig(:osr_config, :name) != @new_changes.dig(:osr_config, :name)
      changes
    end

    private

    def app_display_name(internal_name)
      @app_display_name ||= {}
      @app_display_name[internal_name] ||= begin
        market_place_apps = load_orchestration_apps
        market_place_apps.dig(:installed_apps, internal_name, 'display_name') || internal_name
      end
    end

    def app_action_name(internal_name, action_name)
      @app_action_name ||= {}
      @app_action_name[action_name] ||= begin
        market_place_apps = load_orchestration_apps
        market_place_apps.dig(:installed_apps, internal_name, 'actions', action_name, 'name') || action_name
      end
    end
  end
end
