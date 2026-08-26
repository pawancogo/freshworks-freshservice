# frozen_string_literal: true
require 'spec_helper'
RSpec.describe EmployeeOnboardingWorker do
  include SupportOnboardingControllerMethods
  include LiquidTemplateSafeRenderer
  include EmployeeOnboardingHelper
  include EmployeeOnboarding::TicketMappingHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include Catalog::ItemHelper
  include TicketHelper

  let(:service_request) { create_service_request }
  let(:worker) { described_class.new }
  let(:item_with_quantity) { create_service_item_with_all_dynamic_section_fields(@category.id, {quantity_visibility: true, cost_visibility: true}) }

  before_all do
    @account = Account.fetch_by_id(@account.id)
    @account.make_current
    @account.reload.features.employee_onboarding.create unless @account.reload.features_included?(:employee_onboarding)
    @primary_workspace = Workspace.primary_workspace.make_current
    @requester_group = add_requester_group(@account)
    requester_group_mappings = @requester_group.requester_group_mappings
    @agent_group = create_group(@account, {name:  Faker::Name.name})
    @agent = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                            active: 1, user_roles_attributes: [{role_id: @account.roles.find_by(name: 'Contract Manager').id , scope: 0, group_id: nil}], group_id: @agent_group.id})
    @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
    @initiator_form_name = "actor_#{@initiator_id}"
    @user = User.find(requester_group_mappings.first.requester_id)
    build_form if @account.employee_onboarding_form.nil?
    create_v1_fields_and_actors
    @account.reload
    create_onboarding_kit_fields(@account)
    create_onboarding_kits(@account)
    @tmp_name = 'Test Template'
    @parent_template = create_onboarding_template({name: @tmp_name}, true)
    @template = create_onboarding_template({name: 'Child Template', group_id:1}, false)
    @template1 = create_onboarding_template({name: 'Child Template1', group_id:1}, false)
    @category = create_service_category
    @service_item = create_service_item(@category.id, {name: 'Email Access'})
  end

  describe '#build_item_hash' do
    let(:form_item_data) do
      [
        { 'name' => 'field1', 'value' => 'value1', 'options_meta' => [] },
        { 'name' => 'field2', 'value' => 'value2', 'options_meta' => [
          { 'name' => 'nested_field1', 'value' => 'nested_value1', 'options_meta' => [] },
          { 'name' => 'nested_field2', 'value' => 'nested_value2', 'options_meta' => [
            { 'name' => 'dependent_field1', 'value' => 'dependent_value1' }
          ]}
        ]}
      ]
    end

    it 'builds the item hash correctly' do
      expected_hash = {
        'field1' => 'value1',
        'field2' => 'value2',
        'nested_field1' => 'nested_value1',
        'nested_field2' => 'nested_value2',
        'dependent_field1' => 'dependent_value1'
      }

      result = worker.send(:build_item_hash, form_item_data)
      expect(result).to eq(expected_hash)
    end

    it 'skips entries without a name' do
      form_item_data << { 'value' => 'value_without_name' }
      result = worker.send(:build_item_hash, form_item_data)
      expect(result).not_to include('value_without_name')
    end

    it 'handles empty options_meta' do
      form_item_data << { 'name' => 'field3', 'value' => 'value3', 'options_meta' => [] }
      result = worker.send(:build_item_hash, form_item_data)
      expect(result).to include('field3' => 'value3')
    end
  end

  describe '#save_parent_child_mapping' do
    let(:predecessor_ticket_id) { 1 }
    let(:successor_ticket_id) { 2 }
    let(:account_id) { 1 }

    it 'creates a new TicketMapping if it does not exist' do
      expect(TicketMappings).to receive(:find_or_create_by).with(predecessor_ticket_id: predecessor_ticket_id, successor_ticket_id: successor_ticket_id, account_id: account_id)
      worker.send(:save_parent_child_mapping, predecessor_ticket_id, successor_ticket_id, account_id)
    end

    it 'does not create a TicketMapping if predecessor_ticket_id is nil' do
      expect(TicketMappings).not_to receive(:find_or_create_by)
      worker.send(:save_parent_child_mapping, nil, successor_ticket_id, account_id)
    end

    it 'does not create a TicketMapping if successor_ticket_id is nil' do
      expect(TicketMappings).not_to receive(:find_or_create_by)
      worker.send(:save_parent_child_mapping, predecessor_ticket_id, nil, account_id)
    end
  end

  describe '#predecessor_successor_tickets' do
    let(:ticket_heirarchy) do
      {
        '1' => %w[2 3],
        '2' => ['4'],
        '3' => [],
        '4' => []
      }
    end

    it 'correctly processes the ticket hierarchy' do
      expected_result = {
        '1' => [
          { '2' => ['4'] },
          '3'
        ]
      }
      worker.instance_variable_set(:@ticket_heirarchy, ticket_heirarchy.dup)
      worker.send(:predecessor_successor_tickets, ticket_heirarchy)
      expect(worker.instance_variable_get(:@ticket_heirarchy)).to eq(expected_result)
    end

    it 'handles empty successor tickets' do
      empty_heirarchy = { '1' => [] }
      worker.instance_variable_set(:@ticket_heirarchy, empty_heirarchy.dup)
      worker.send(:predecessor_successor_tickets, empty_heirarchy)
      expect(worker.instance_variable_get(:@ticket_heirarchy)).to eq(empty_heirarchy)
    end

    it 'does not modify the hierarchy if no successors are present' do
      no_successors = { '1' => [], '2' => [] }
      worker.instance_variable_set(:@ticket_heirarchy, no_successors.dup)
      worker.send(:predecessor_successor_tickets, no_successors)
      expect(worker.instance_variable_get(:@ticket_heirarchy)).to eq(no_successors)
    end
  end

  describe '#build_field_data_hash' do
    let(:check_list_entry) { double('CheckListEntry') }
    let(:form_field_data) { { 1 => { 'field1' => { id: 'field1', value: 'value1' }, 'field2' => { id: 'field2', value: 'value2' } } } }

    it 'returns an empty array when template_data field_data is empty' do
      allow(check_list_entry).to receive(:template_data).and_return({ field_data: [] })
      result = worker.send(:build_field_data_hash, check_list_entry, form_field_data)
      expect(result).to eq([])
    end

    it 'returns the correct field data hash when template_data field_data is present' do
      allow(check_list_entry).to receive(:template_data).and_return({ field_data: %w[1.field1 1.field2] })
      result = worker.send(:build_field_data_hash, check_list_entry, form_field_data)
      expect(result).to eq([{ id: 'field1', value: 'value1' }, { id: 'field2', value: 'value2' }])
    end

    it 'ignores fields that are not present in form_field_data' do
      allow(check_list_entry).to receive(:template_data).and_return({ field_data: %w[1.field1 1.field3] })
      result = worker.send(:build_field_data_hash, check_list_entry, form_field_data)
      expect(result).to eq([{ id: 'field1', value: 'value1' }])
    end

    it 'returns an empty array when actor_data is not present in form_field_data' do
      allow(check_list_entry).to receive(:template_data).and_return({ field_data: ['2.field1'] })
      result = worker.send(:build_field_data_hash, check_list_entry, form_field_data)
      expect(result).to eq([])
    end
  end

  describe '#create tickets' do
    it 'creates tickets with associated onboarding items' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields, [item_with_quantity.id])
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      @onboarding_items = {}
      onb_req.actor_data.each do |onboarding_data|
        @onboarding_items.merge! onboarding_data.item_data
      end
      allow_any_instance_of(EmployeeOnboardingTemplate).to receive(:get_item_data).and_return(@onboarding_items.keys.map(&:to_i))
      worker.perform({ onboarding_req_id: onb_req.id })
      onb_req.reload
      expect(onb_req.ticket_id).not_to be_nil
    end

    it 'creates a parent ticket if ticket_id is blank' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields, [item_with_quantity.id])
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      allow_any_instance_of(EmployeeOnboardingTemplate).to receive(:get_field_data).and_return(@account.employee_onboarding_form.form_data[:fields].keys)
      allow_any_instance_of(EmployeeOnboardingTemplate).to receive(:get_item_data).and_return([1, 2, 3])
      worker.perform({ onboarding_req_id: onb_req.id })
      onb_req.reload
      expect(onb_req.ticket_id).not_to be_nil
    end

    it 'uses existing ticket if ticket_id is present' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields, [item_with_quantity.id])
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      allow_any_instance_of(EmployeeOnboardingTemplate).to receive(:get_field_data).and_return(@account.employee_onboarding_form.form_data[:fields].keys)
      allow_any_instance_of(EmployeeOnboardingTemplate).to receive(:get_item_data).and_return([2, 3])
      worker.perform({ onboarding_req_id: onb_req.id })
      onb_req.status = 3
      onb_req.save!
      worker.perform({ onboarding_req_id: onb_req.id })
      onb_req.reload
      expect(onb_req.ticket_id).not_to be_nil
    end

    it 'creates onboarding tickets with child template' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields, [item_with_quantity.id])
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      allow_any_instance_of(EmployeeOnboardingTemplate).to receive(:is_parent_template).and_return(false)
      worker.perform({ onboarding_req_id: onb_req.id })
      onb_req.reload
      expect(onb_req.ticket_id).not_to be_nil
    end

    it 'creates predecessor and successor tickets' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      @template.update(parent_template_id: @parent_template.id)
      @template1.update(parent_template_id: @template.id)
      worker.perform({ onboarding_req_id: onb_req.id })
      onb_req.reload
      expect(onb_req.ticket_id).not_to be_nil
    end

    it 'returns nil if invalid onboarding request id is passed' do
      expect(worker.perform({ onboarding_req_id: 1 })).to be nil
    end

    it 'returns empty catalog items if service catalog is not enabled' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields, [item_with_quantity.id])
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:service_catalog_enabled?).and_return(false)
      worker.perform({ onboarding_req_id: onb_req.id })
      expect(worker.instance_variable_get(:@catalog_items)).to eq({})
    end

    it 'logs error details when an exception is raised' do
      worker.instance_variable_set(:@eob_parent_ticket, service_request)
      allow(worker).to receive(:create_onboarding_tickets).and_raise(StandardError)
      allow(@eob_parent_ticket).to receive(:enqueue_special_workflow_job)
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      create_onboarding_request(form_data.to_json)
      onb_req = @account.employee_onboardings.last
      expect(Rails.logger).to receive(:error).at_least(:once)
      worker.perform({ onboarding_req_id: onb_req.id })
    end

    it 'raises error when onboarding form is empty' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields, [item_with_quantity.id])
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive(:employee_onboarding_form).and_return(nil)
      expect { worker.perform({ onboarding_req_id: onb_req.id }) }.to raise_error(NoMethodError)
    end

    it 'raises error when invalid ticket id is present' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields, [item_with_quantity.id])
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      worker.instance_variable_set(:@parent_ticket_id, 2)
      expect { worker.perform({ onboarding_req_id: onb_req.id }) }.to raise_error(NoMethodError)
    end

    it 'raises an error when invalid data is passed' do
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      category = create_service_category
      catalog_item = @account.catalog_items.find_by(name: 'EOB Sample Catalog')
      catalog_item.destroy! if catalog_item.present?
      options = { name: 'EOB Sample Catalog', choices: [{id: 'first', value: 'first', position: 1}, {id: 'second', value: 'second', position: 2}, {id: 'third', value: 'third', position: 3}]}
      catalog_item = create_service_item_with_all_custom_fields(category.id, options)
      form_data = construct_form_data(form.fields, [catalog_item.id])
      create_onboarding_request(form_data.to_json)
      onb_req = @account.reload.employee_onboardings.last
      ticket = create_ticket(status: 2)
      ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding]
      ticket.save!
      onb_req.ticket_id = ticket.id
      onb_req.save!
      worker.instance_variable_set(:@parent_ticket_id, 2)
      expect(Rails.logger).to receive(:error).at_least(:once)
      expect { worker.perform({ onboarding_req_id: onb_req.id }) }.to raise_error(NoMethodError)
    end
  end
end
