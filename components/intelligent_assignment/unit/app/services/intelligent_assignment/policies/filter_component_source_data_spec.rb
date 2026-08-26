# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Base
    end
  end
end

module BusinessRules
  module FilterComponentHelper
    def filter_component_source_data
    end

    def approval_status_hash
      {
        name: 'approval_status',
        dom_type: 'dropdown',
        field_type: 'default_approval_status',
        label: 'Approval Status',
        module_name: 'ticket',
        choices: {}
      }
    end
  end
end

require "#{ROOT}/components/intelligent_assignment/app/services/intelligent_assignment/policies/filter_component_source_data.rb"

RSpec.describe IntelligentAssignment::Policies::FilterComponentSourceData, type: :unit do
  let(:item) {  double('Policy') }
  let(:validator) {  double('validator') }
  let(:delegator) {  double('delegator') }
  let(:options) { {validator: validator, delegator: delegator} }
  let(:params)  { {modules: %w[ticket current_user]} }
  let(:response_obj) { [{name: 'ticket', choices: []}] }
  let(:account_obj) { double('Account', service_catalog_enabled?: true) }
  before do
    stub_const('Account', Class.new)
    allow(Account).to receive(:current).and_return(account_obj)
    stub_const('Helpdesk::Utils::LocaleMethods', Class.new)
    allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:initialize).and_return(true)
    allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale).and_return(true)
    stub_const('Itil', Module.new)
    stub_const('Itil::Approval', Class.new)
    stub_const('Itil::Approval::APPROVAL_NAMES_BY_KEY', {})
    allow(Itil::Approval).to receive(:translate_approval_name_by_token).and_return({})
  end

  context 'failure' do
     it 'should return false if invalid params is true' do
       allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(true)
       obj = described_class.new(item: item, params: params, options: {validator: validator, delegator: delegator} )
       expect(obj.call).to be(false)
     end
   end

  context 'success' do
    before do
       allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:invalid_params?).and_return(false)
       allow_any_instance_of(IntelligentAssignment::Policies::FilterComponentSourceData).to receive(:filter_component_source_data).and_return(response_obj)
       allow_any_instance_of(Array).to receive(:index_with).and_return({'ticket' => 'xxx', 'current_user' => 'xxx' })
       @obj = described_class.new(item: item, params: params, options: {validator: validator, delegator: delegator} )

     end
    it 'should call set locale' do
      expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale).once
      @obj.call
    end

    it 'should call initalize mod' do
      @obj.call
      expect(@obj.instance_variable_get('@label_hash').keys).to eq(params[:modules])
      expect(@obj.instance_variable_get('@top_level_catalog_choices')).to be(true)
    end

    it 'should call filter_component_source_data and populate response' do
      expect_any_instance_of(IntelligentAssignment::Policies::FilterComponentSourceData)
             .to receive(:filter_component_source_data).once.and_return(response_obj)
      response = @obj.call
      expect(response).to include(
        a_hash_including(
          name: 'ticket',
          choices: array_including(
            a_hash_including(
              name: 'approval_status',
              dom_type: 'dropdown',
              field_type: 'default_approval_status',
              label: 'Approval Status',
              module_name: 'ticket'
            )
          )
        )
      )
    end

    it 'should return response with proper structure from filter_component_source_data' do
      allow_any_instance_of(IntelligentAssignment::Policies::FilterComponentSourceData)
        .to receive(:filter_component_source_data).and_return(response_obj)

      response = @obj.call
      expect(response).to be_an(Array)
      expect(response.first).to be_a(Hash)
      expect(response.first[:name]).to eq('ticket')
      expect(response.first[:choices]).to be_an(Array)
      approval_choice = response.first[:choices].find { |choice| choice[:name] == 'approval_status' }
      expect(approval_choice).not_to be_nil
      expect(approval_choice[:dom_type]).to eq('dropdown')
      expect(approval_choice[:field_type]).to eq('default_approval_status')
      expect(approval_choice[:label]).to eq('Approval Status')
      expect(approval_choice[:module_name]).to eq('ticket')
      expect(approval_choice[:choices]).to eq({})
      expect(response.first[:choices].length).to eq(1)
    end
  end

  let(:account) { double('Account', service_catalog_enabled?: true) }
  let(:service) { described_class.new(item: nil, params: params, options: { account: account }) }

  describe '#load_basic_field_data' do
    let(:module_name) { 'ticket' }
    let(:is_task)     { false }

    let(:base_field_data) do
      {
        name: 'base_name',
        label: 'Base Label',
        field_type: 'base_type',
        dom_type: 'text',
        ignore_action: nil,
        module_name: 'ticket'
      }
    end

    before do
      allow_any_instance_of(IntelligentAssignment::Policies::Base).to receive(:initialize).and_return(true)
      # Stub the parent implementation (super)
      allow_any_instance_of(BusinessRules::FilterComponentHelper)
        .to receive(:load_basic_field_data)
        .and_return(base_field_data)
    end

    it 'renames requester to requester_id and sets translated label' do
      field = instance_double(
        'Field',
        name: 'requester',
        field_name: 'requester',
        multi_select_field?: false,
        all_lookup_field?: false
      )
      allow(field).to receive(:try).with(:multi_select_field?).and_return(false)
      allow(field).to receive(:try).with(:all_lookup_field?).and_return(false)
      allow(I18n).to receive(:t)
        .with('custom_reports.ticket.filter.requester_id')
        .and_return('Requester ID')

      expect_any_instance_of(BusinessRules::FilterComponentHelper)
        .to receive(:load_basic_field_data)
        .with(field, module_name, is_task)
        .and_return(base_field_data)

      result = service.send(:load_basic_field_data, field, module_name, is_task)
      expect(result[:name]).to eq('requester_id')
      expect(result[:label]).to eq('Requester ID')
      expect(result[:field_type]).to eq('base_type')
    end

    it 'uses field.field_name for multi_select fields' do
      field = instance_double(
        'Field',
        name: 'priority',
        field_name: 'priority_ids',
        multi_select_field?: true,
        all_lookup_field?: false
      )
      allow(field).to receive(:try).with(:multi_select_field?).and_return(true)
      allow(field).to receive(:try).with(:all_lookup_field?).and_return(false)

      result = service.send(:load_basic_field_data, field, module_name, is_task)
      expect(result[:name]).to eq('priority_ids')
    end

    it 'uses field.field_name for all_lookup fields' do
      field = instance_double(
        'Field',
        name: 'department',
        field_name: 'department_id',
        multi_select_field?: false,
        all_lookup_field?: true
      )
      allow(field).to receive(:try).with(:multi_select_field?).and_return(false)
      allow(field).to receive(:try).with(:all_lookup_field?).and_return(true)

      result = service.send(:load_basic_field_data, field, module_name, is_task)
      expect(result[:name]).to eq('department_id')
    end

    it 'keeps base data for normal fields' do
      field = instance_double(
        'Field',
        name: 'status',
        field_name: 'status',
        multi_select_field?: false,
        all_lookup_field?: false
      )
      allow(field).to receive(:try).with(:multi_select_field?).and_return(false)
      allow(field).to receive(:try).with(:all_lookup_field?).and_return(false)

      result = service.send(:load_basic_field_data, field, module_name, is_task)
      expect(result[:name]).to eq('base_name')
      expect(result[:label]).to eq('Base Label')
    end
  end

  describe '#should_render_requested_parent_fields' do
    it 'returns true for ticket (TICKET constant)' do
      expect(service.send(:should_render_requested_parent_fields, 'ticket')).to be true
    end

    it 'returns false for non-ticket modules' do
      expect(service.send(:should_render_requested_parent_fields, 'problem')).to be false
      expect(service.send(:should_render_requested_parent_fields, 'change')).to be false
      expect(service.send(:should_render_requested_parent_fields, 'current_user')).to be false
    end
  end
end
