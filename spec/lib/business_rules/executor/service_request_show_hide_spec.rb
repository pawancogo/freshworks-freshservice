# frozen_string_literal: true
require 'spec_helper'

RSpec.describe BusinessRules::Executor::ServiceRequestShowHide do
  include BusinessRuleHelper
  include Catalog::ItemHelper

  before_all do
    @account = @account.make_current
    ActsAsTenant.current_tenant = @account
    @category = create_service_category
    category_id = @category.id
    @service_request = create_service_request
    @custom_service_item = create_service_item_with_custom_fields(category_id, {label_value: %w(custom_number_field custom_decimal_field custom_checkbox_field)})
    @custom_requested_item = create_catalog_requested_item(@service_request.id, @custom_service_item.id, 1)
    @service_request.update({ requested_catalog_items: [
        @custom_requested_item
    ]})
    @service_request.reload
    @rule_filter = {
        module_type: :service_request,
        form_type: :edit_form,
        user_type: :agent,
        rule_type: :client_side
    }
    @show_hide_br = create_sr_show_hide_br
  end

  context 'ServiceRequestShowHide executer - for non eob context' do
    it '#with show and hide rules - fields_hidden must not be blank' do
      show_hide_executor = BusinessRules::Executor::ServiceRequestShowHide.new(@service_request, @rule_filter, @custom_requested_item.id)
      fields_hidden = show_hide_executor.hidden_item_fields.dig(@custom_requested_item.item_id.to_s)
      expect(fields_hidden.blank?).to eq(false)
    end

    it '#current_requested_catalog_item_id - req_item_id must have a value' do
      show_hide_executor = BusinessRules::Executor::ServiceRequestShowHide.new(@service_request, @rule_filter, @custom_requested_item.id)
      req_item_id = show_hide_executor.safe_send('current_requested_catalog_item_id')
      expect(req_item_id).to eq(@custom_requested_item.id)
    end
  end

  context 'ServiceRequestShowHide executer - for eob context' do
    it '#with show and hide rules - fields_hidden must not be blank' do
      show_hide_executor = create_eob_show_hide_executor
      fields_hidden = show_hide_executor.hidden_item_fields.dig(@custom_requested_item.item_id.to_s)
      expect(fields_hidden.blank?).to eq(false)
    end
  end

  context 'ServiceRequestShowHide executer - for SR' do
    it 'should fetch Service Request BusinessRules with workspace context' do

      primary_ws = Account.current.workspaces.primary_workspace
      ws_service_request = create_service_request({workspace_id: primary_ws.display_id})
      allow_any_instance_of(BusinessRules::Executor::ServiceRequestShowHide).to receive(:duplicate_entity).and_return(ws_service_request)
      category = create_service_category
      category.workspace_id = primary_ws.display_id
      category.save(validate: false)
      ws_custom_service_item = create_service_item_with_custom_fields(category.id, {label_value: %w(custom_number_field custom_decimal_field custom_checkbox_field), workspace_id: primary_ws.display_id})
      ws_custom_requested_item = create_catalog_requested_item(ws_service_request.id, ws_custom_service_item.id, 1)
      ws_service_request.update({ requested_catalog_items: [ws_custom_requested_item]})
      ws_service_request.reload
      create_business_rule({
        workspace_id: primary_ws.display_id,
        module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
        user_type: BusinessRules::Constants::USER_TYPE[:both],
        item_id: ws_service_request.requested_catalog_items.first.item_id,
        rule_data: {action_data: {action: [{name: ['group_id'], property: 'hide'}, {name: ['owner_id'], property: 'show'}]}, condition_data: {all: nil}}
      })
      show_hide_executor = BusinessRules::Executor::ServiceRequestShowHide.new(ws_service_request, @rule_filter, ws_custom_service_item.id)
      expect(show_hide_executor.instance_variable_get(:@rule_list).count).to eq(2)
    ensure

    end

    it 'should fetch Service Request BusinessRules with account context' do
      service_request = create_service_request
      allow_any_instance_of(BusinessRules::Executor::ServiceRequestShowHide).to receive(:duplicate_entity).and_return(service_request)
      category = create_service_category
      category.save(validate: false)
      custom_service_item = create_service_item_with_custom_fields(category.id, {label_value: %w(custom_number_field custom_decimal_field custom_checkbox_field)})
      custom_requested_item = create_catalog_requested_item(service_request.id, custom_service_item.id, 1)
      service_request.update({ requested_catalog_items: [custom_requested_item]})
      service_request.reload
      create_business_rule({
        module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
        user_type: BusinessRules::Constants::USER_TYPE[:both],
        item_id: service_request.requested_catalog_items.first.item_id,
        rule_data: {action_data: {action: [{name: ['group_id'], property: 'hide'}, {name: ['owner_id'], property: 'show'}]}, condition_data: {all: nil}}
      })
      show_hide_executor = BusinessRules::Executor::ServiceRequestShowHide.new(service_request, @rule_filter, custom_service_item.id)
      expect(show_hide_executor.instance_variable_get(:@rule_list).count).to eq(2)
    end
  end

  context 'non-editable fields' do
    it 'returns non-editable fields when some fields are marked as not editable' do
      field_states = {
        'field1' => { editable: false },
        'field2' => { editable: true },
        'field3' => { editable: false }
      }
      required_field_state = { 'item1' => field_states }
      service_request = described_class.allocate
      service_request.instance_variable_set(:@required_field_state, required_field_state)

      expect(service_request.non_editable_fields).to match_array(%w(field1 field3))
    end

    it 'processes actions to enable fields correctly' do
      service_request = described_class.allocate
      service_request.instance_variable_set(:@required_field_state, {})

      action_list = [{ 'name' => %w(field1 field2), 'property' => 'enable' }]
      service_request.send(:process_actions, action_list, 'item1')

      field_states = service_request.instance_variable_get(:@required_field_state)['item1']
      expect(field_states['field1'][:editable]).to eq(true)
      expect(field_states['field2'][:editable]).to eq(true)
    end

    it 'processes actions to disable fields correctly' do
      service_request = described_class.allocate
      service_request.instance_variable_set(:@required_field_state, {})

      action_list = [{ 'name' => %w(field1 field2), 'property' => 'disable' }]
      service_request.send(:process_actions, action_list, 'item1')

      field_states = service_request.instance_variable_get(:@required_field_state)['item1']
      expect(field_states['field1'][:editable]).to eq(false)
      expect(field_states['field2'][:editable]).to eq(false)
    end
  end

  def create_sr_show_hide_br
    create_business_rule({
      module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
      user_type: BusinessRules::Constants::USER_TYPE[:both],
      item_id: @service_request.requested_catalog_items.first.item_id,
      rule_data: {action_data: {action: [{name: ['group_id'], property: 'hide'}, {name: ['owner_id'], property: 'show'}]}, condition_data: {all: nil}}
    })
  end

  def create_eob_show_hide_executor
    item_id = @service_request.requested_catalog_items.first.item_id
    return BusinessRules::Executor::ServiceRequestShowHide.new(
      @service_request,
      @rule_filter,
      @custom_requested_item.id,
      context: :employee_onboarding,
      item_id: item_id,
      rci_values: {
        item_id: item_id,
        selected: true,
        requested_item_value_attributes: {@service_request.requested_catalog_items.first.item.fields.first.name => 1},
        quantity: 1
      }
    )
  end
end
