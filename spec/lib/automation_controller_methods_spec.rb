# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AutomationControllerMethods do
  include AutomationControllerMethods
  include WorkspaceHelper
  include TicketHelper
  include Itil::BoLegoHelper
  include WorkspaceTestHelper
  include WorkspaceHelper
  include Itil::ChangeHelper

  describe 'ESM scenarios' do
    before do
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @test_object = Object.new.extend(AutomationControllerMethods)
    end

    it 'should lcheck ms field actions and filters' do
      ticket_drop_field = create_multiselect_dropdown_field
      Account.current.clear_ticket_multi_select_fields_from_cache
      new_ws = create_workspace(primary: false)
      allow(Workspace).to(receive(:current).and_return(new_ws))
      response = @test_object.safe_send(:add_multiselect_actions, {ticket_drop_field.name => ticket_drop_field.label})
      expect(response.key?(ticket_drop_field.name)).to eq(true)
      response = @test_object.safe_send(:add_multi_select_filters, {ticket_drop_field.name => ticket_drop_field.label})
      expect(response.key?(ticket_drop_field.name)).to eq(true)
      ticket_drop_field.destroy!
    ensure
      new_ws.destroy
    end

    it 'should clear and get status values' do

      statuses = Account.current.ticket_statuses
      @primary_ws.make_current
      statuses.first.clear_statuses_cache
      @global_ws.make_current
      statuses.first.clear_statuses_cache
      @global_ws.ticket_status_values_from_cache
      allow_any_instance_of(Workspace).to receive(:enabled_status_ids).and_return(statuses.first.id)
      @primary_ws.ticket_status_values_from_cache
    end

    it 'should get task fields with workspace field' do
      test_ws = create_workspace(primary: false)
      @test_object.instance_variable_set('@groups', Account.current.groups)
      @test_object.instance_variable_set('@watcher_agents', [])
      response = @test_object.safe_send(:task_fields, 'ticket')
      expect(response[0][:name]).to eq('workspace_id')
    ensure
      test_ws.destroy
    end
  end

  describe 'Module Lookup Fields' do

    it 'ticket with custom object lookup fields' do
      @test_object = Object.new.extend(AutomationControllerMethods)
      test_bo, dummy_entity = create_test_bo
      allow(Lego::LegoEntity).to receive(:find).and_return(dummy_entity)
      allow(Lego::LegoRecord).to receive(:where).and_return(record_stub)
      allow_any_instance_of(Account).to receive(:ticket_custom_lookup?).and_return(true)
      custom_lookup_field = create_ticket_lookup_field({ data_source: "bo_#{test_bo.id}", bo_id: test_bo.id })
      @test_object.instance_variable_set(:@lookup_fields, [custom_lookup_field])
      action_data_hash = [{ name: custom_lookup_field.name, field_type: custom_lookup_field.field_type, setter: "update_to_lf", value: "1" }]
      allow(@test_object).to receive(:action_data).and_return(action_data_hash)
      allow(@test_object).to receive(:action).and_return('edit'.to_sym)
      action_hsh = []
      @test_object.safe_send(:add_lookup_actions, action_hsh)
      expect(action_hsh.size).to be_eql(1)
    ensure
      custom_lookup_field.destroy
      test_bo.destroy
    end

    it 'change with custom object lookup fields' do
      @test_object = Object.new.extend(AutomationControllerMethods)
      custom_lookup_field = create_change_lookup_field
      @test_object.instance_variable_set(:@lookup_fields, [custom_lookup_field])
      action_data_hash = [{ name: custom_lookup_field.name, field_type: custom_lookup_field.field_type, setter: "update_to_lf", value: "1" }]
      allow(@test_object).to receive(:action_data).and_return(action_data_hash)
      allow(@test_object).to receive(:action).and_return('edit'.to_sym)
      allow(custom_lookup_field).to receive(:respond_to?).with(:module_name).and_return(false)
      allow(Bullet::Detector::NPlusOneQuery).to receive(:call_association).and_return(false)
      action_hsh = []
      @test_object.safe_send(:add_lookup_actions, action_hsh)
      expect(action_hsh.size).to be_eql(1)
    ensure
      custom_lookup_field.destroy
    end
  end
end
