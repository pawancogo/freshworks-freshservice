require 'spec_helper'
require(Rails.root.join("components/workload/app/controllers/workload/settings_controller.rb"))
module Workload
  RSpec.describe SettingsController, type: :controller, v2_controller: true do
    routes { Workload::Engine.routes }
    include(::PlanningFieldsHelper)
    before do
      setup
      Sidekiq::Worker.clear_all
    end
    def enable_wlm_config
      wlm_config = ::Config.workload_management_config&.with_indifferent_access
      workload_settings_hash = if wlm_config.present? then
        wlm_config.merge(:enabled => true)
      else
        { :enabled => true }
      end
      current_account.configs.workload_management = workload_settings_hash.deep_symbolize_keys
    end
    def disable_wlm_config
      wlm_config = ::Config.workload_management_config&.with_indifferent_access
      workload_settings_hash = if wlm_config.present? then
        wlm_config.merge(:enabled => false)
      else
        { :enabled => false }
      end
      current_account.configs.workload_management = workload_settings_hash.deep_symbolize_keys
    end
    def delete_planning_fields_in_task_form
      ["Ticket", "Problem", "Change", "Release"].each do |mod|
        it_task_form = Account.current.service_forms.find_by(:name => ("#{mod} Task Form"))
        next if it_task_form.blank?
        ["planned_effort", "planned_end_date", "planned_start_date"].each do |field_name|
          field = it_task_form.find_field_by(:name, field_name)
          it_task_form.delete_field(field.id) if field.present?
        end
      end
    end
    def stub_empty_ticket_task_form

      allow_any_instance_of(Account).to receive(:ticket_task_form).and_return(nil)
    end
    it('show settings') do
      unless Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end
      default_config = { 'workload_settings' => ({ 'allocation_levels' => ({ 'low_workload' => ({ 'percentage' => 80, 'inclusive' => false }), 'high_workload' => ({ 'percentage' => 100, 'inclusive' => false }) }) }), 'enabled' => false }
      wlm_settings_config = (Account.current.get_wlm_config or default_config)
      get(:show, controller_params)
      assert_response(200)
      expect(wlm_settings_config[:workload_settings].deep_symbolize_keys).to(eq(JSON.parse(response.body)['workload_settings'].deep_symbolize_keys))
      expect(wlm_settings_config[:enabled]).to(eq(JSON.parse(response.body)['enabled']))
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
    end
    it('update settings') do
      unless Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end
      settings = { 'allocation_levels' => ({ 'low_workload' => ({ 'percentage' => 80, 'inclusive' => true }), 'high_workload' => ({ 'percentage' => 90, 'inclusive' => false }) }) }
      put(:update, construct_params(setting: settings))
      assert_response(200)
      expect(settings["allocation_levels"]).to(eq(JSON.parse(response.body)["workload_settings"]["allocation_levels"]))
    end
    it('update settings failure one') do
      unless Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end
      settings = { 'allocation_levels' => ({ 'low_workload' => ({ 'percentage' => 80, 'inclusive' => true }) }) }
      put(:update, setting: settings, version: 'private', format: 'json')
      assert_response(400)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
    end
    it('update settings failure two') do
      unless Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end
      settings = { 'allocation_levels' => ({ 'low_workload' => ({ 'percentage' => 'string', 'inclusive' => true }), 'high_workload' => ({ 'percentage' => 'string', 'inclusive' => false }) }) }
      put(:update, setting: settings, version: 'private', format: 'json')
      assert_response(400)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
    end
    it('update settings failure three') do
      unless Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end
      settings = { 'allocation_levels' => ({ 'low_workload' => ({ 'percentage' => 80, 'inclusive' => 'string' }), 'high_workload' => ({ 'percentage' => 90, 'inclusive' => 'string' }) }) }
      put(:update, setting: settings, version: 'private', format: 'json')
      assert_response(400)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
    end
    it('update settings failure four') do
      unless Account.current.workload_management_enabled? then
        allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true)
      end
      settings = { 'allocation_levels' => ({ 'low_workload' => ({ 'percentage' => 80, 'inclusive' => true }), 'high_workload' => ({ 'percentage' => 70, 'inclusive' => false }) }) }
      put(:update, setting: settings, version: 'private', format: 'json')
      assert_response(400)
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(false)
    end
    it('workload off') do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true) unless Account.current.workload_management_enabled?
      seed_planning_fields
      enable_wlm_config
      settings = { :enabled => false }
      put(:update, construct_params(settings))
      assert_response(200)
      expect(settings[:enabled]).to(eq(JSON.parse(response.body)["enabled"]))
    end
    it('workload off without task form') do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true) unless Account.current.workload_management_enabled?
      stub_empty_ticket_task_form
      seed_planning_fields
      enable_wlm_config
      settings = { :enabled => false }
      put(:update, construct_params(settings))
      assert_response(200)
      expect(settings[:enabled]).to(eq(JSON.parse(response.body)["enabled"]))

    end
    it('workload off without task form fields') do
      allow_any_instance_of(Account).to receive(:workload_management_enabled?).and_return(true) unless Account.current.workload_management_enabled?
      seed_planning_fields
      delete_planning_fields_in_task_form
      enable_wlm_config
      settings = { :enabled => false }
      put(:update, construct_params(settings))
      assert_response(200)
      expect(settings[:enabled]).to(eq(JSON.parse(response.body)["enabled"]))
      seed_task_planning_fields
    end
  end
end
