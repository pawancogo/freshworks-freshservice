# frozen_string_literal: true
require 'spec_helper'

RSpec.describe TimesheetsFeature do
  include ConfigHelper
  include WorkspaceHelper

  before_all do
    display_id = @account.workspaces.maximum(:display_id) + 1
    @new_ws1 = create_workspaces(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: display_id)
    display_id = display_id + 1
    @new_ws2 = create_workspaces(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:hr], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: display_id)
  end

  it 'should remove timesheets closure rule for tickets in configs on feature removal' do
    Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
    [@new_ws1, @new_ws2].each do |workspace|
      workspace.make_current
      create_ticket_config({config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved:['check_ticket_time_tracker']}, service_request: {closed: [], resolved: []}}}})
      existing_config = ::Config.ws_closure_rules_ticket_config(workspace)
      expect(existing_config[:ticket][:incident][:closed]).to eq(['check_ticket_time_tracker'])
      expect(existing_config[:ticket][:incident][:resolved]).to eq(['check_ticket_time_tracker'])
      Workspace.reset_current
    end

    TimesheetsFeature.new.send(:update_closure_rules_ticket_config)
    Account.current.workspaces.each do |workspace|
      next unless [@new_ws1, @new_ws2].include?(workspace)
      existing_config = ::Config.ws_closure_rules_ticket_config(workspace)
      expect(existing_config[:ticket][:incident][:closed]).not_to include('check_ticket_time_tracker')
      expect(existing_config[:ticket][:incident][:resolved]).not_to include('check_ticket_time_tracker')
    end
  end

  it 'should remove timesheets closure rule for tickets in configs on feature removal and reset to earlier workspace' do
    Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
    [@new_ws1, @new_ws2].each do |workspace|
      workspace.make_current
      create_ticket_config({config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved:['check_ticket_time_tracker']}, service_request: {closed: [], resolved: []}}}})
      existing_config = ::Config.ws_closure_rules_ticket_config(workspace)
      expect(existing_config[:ticket][:incident][:closed]).to eq(['check_ticket_time_tracker'])
      expect(existing_config[:ticket][:incident][:resolved]).to eq(['check_ticket_time_tracker'])
      Workspace.reset_current
    end

    @new_ws1.make_current
    TimesheetsFeature.new.send(:update_closure_rules_ticket_config)
    Account.current.workspaces.each do |workspace|
      next unless [@new_ws1, @new_ws2].include?(workspace)
      existing_config = ::Config.ws_closure_rules_ticket_config(workspace)
      expect(existing_config[:ticket][:incident][:closed]).not_to include('check_ticket_time_tracker')
      expect(existing_config[:ticket][:incident][:resolved]).not_to include('check_ticket_time_tracker')
    end
    expect(Workspace.current).to eq(@new_ws1)
  end

  it 'should remove timesheets closure rule for tickets in configs on feature removal for HR like workspace' do
    Config.where(config_type: ::Config::TYPES[:closure_rules_ticket]).destroy_all
    [@new_ws1, @new_ws2].each do |workspace|
      workspace.make_current
      create_ticket_config({config: {ticket: {incident: {closed: ['check_ticket_time_tracker'], resolved:['check_ticket_time_tracker']}, alert: nil}}})
      existing_config = ::Config.ws_closure_rules_ticket_config(workspace)
      expect(existing_config[:ticket][:incident][:closed]).to eq(['check_ticket_time_tracker'])
      expect(existing_config[:ticket][:incident][:resolved]).to eq(['check_ticket_time_tracker'])
      Workspace.reset_current
    end

    @new_ws1.make_current
    TimesheetsFeature.new.send(:update_closure_rules_ticket_config)
    Account.current.workspaces.each do |workspace|
      next unless [@new_ws1, @new_ws2].include?(workspace)
      existing_config = ::Config.ws_closure_rules_ticket_config(workspace)
      expect(existing_config[:ticket][:incident][:closed]).not_to include('check_ticket_time_tracker')
      expect(existing_config[:ticket][:incident][:resolved]).not_to include('check_ticket_time_tracker')
    end
    expect(Workspace.current).to eq(@new_ws1)
  end
end
