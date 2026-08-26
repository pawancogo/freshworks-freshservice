# frozen_string_literal: true
require 'rails_helper'

RSpec.describe SandboxManagement::TicketAssignmentPolicyConfiguration, type: :model do
  # Lightweight value object for picklists
  Choice = Struct.new(:id, :display_id, :value) do
    def safe_send(method)
      respond_to?(method) ? public_send(method) : nil
    end
  end

  let(:policy) { instance_double('IntelligentAssignment::Policy') }

  let(:config) do
    described_class.new(model: policy).tap do |c|
      allow(c).to receive(:model).and_return(policy) # ensures non-nil
    end
  end

  let(:workspace) { Workspace.first }
  let(:account)   { Account.first }
  let(:contact_form) { instance_double('ContactForm') }

  let(:dropdown_field) do
    instance_double(
      'Helpdesk::TicketField',
      id: 101, name: 'priority', field_type: 'custom_dropdown', prefered_ff_col: 'ff_col_priority',
      picklist_values: [Choice.new(401, '4', '4')]
    )
  end

  let(:multi_select_field) do
    instance_double(
      'Helpdesk::TicketField',
      id: 102, name: 'labels', field_type: 'custom_multi_select_dropdown', prefered_ff_col: 'ff_col_labels',
      picklist_values: [Choice.new(501, 'D1', nil), Choice.new(502, 'D2', nil)]
    )
  end

  let(:requester_field) do
    instance_double(
      'Helpdesk::ContactField',
      id: 103, name: 'requester_name', field_type: 'text', prefered_ff_col: nil, picklist_values: nil
    )
  end

  before do
    # Current contexts
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:contact_form).and_return(contact_form)

    # Caches
    allow(workspace).to receive(:all_ticket_fields_from_cache).and_return([dropdown_field, multi_select_field])
    allow(contact_form).to receive(:contact_fields_from_cache).and_return([requester_field])

    # Source/status caches
    allow(workspace).to receive(:ticket_sources_from_cache)
      .and_return([instance_double('Helpdesk::TicketSource', id: 11, choice_id: 7)])
    allow(account).to receive(:ticket_status_values_from_cache)
      .and_return([instance_double('TicketStatusValue', id: 22, status_id: 5)])
  end

  def model_data_for(conditions_hash)
    { data: { conditions: conditions_hash } }
  end

  describe '#scoper' do
    it 'chains where(module_type: :ticket).order(position: :asc) on assignment_policies' do
      ap  = double('AP')
      ap2 = double('AP2')
      expect(workspace).to receive(:assignment_policies).and_return(ap)
      expect(ap).to receive(:where).with(module_type: :ticket).and_return(ap2)
      expect(ap2).to receive(:order).with(position: :asc).and_return([:ok])

      expect(config.scoper).to eq([:ok])
    end
  end

  describe '#export' do
    it 'delegates to blueprint with view: :config_export' do
      expect(IntelligentAssignment::PolicyBlueprint)
        .to receive(:render_as_hash)
        .with(policy, view: :config_export)
        .and_return(result: :hash)

      expect(config.export).to eq(result: :hash)
    end
  end

  describe '#pre_import_hook' do
    it 'symbolizes keys and transforms integer field names to actual names' do
      incoming = model_data_for(
        'all' => [
          { 'name' => dropdown_field.id, 'value' => 401, 'field_type' => 'custom_dropdown', 'evaluate_on' => 'ticket' },
          { 'name' => multi_select_field.id, 'value' => [501, 502], 'field_type' => 'custom_multi_select_dropdown', 'evaluate_on' => 'ticket' },
          { 'name' => requester_field.id, 'value' => 'x', 'field_type' => 'text', 'evaluate_on' => 'requester' }
        ]
      )
      out = config.pre_import_hook(incoming.with_indifferent_access)
      all = out[:data][:conditions][:all]

      expect(all[0][:name]).to eq('priority')
      expect(all[1][:name]).to eq('ff_col_labels')
      expect(all[2][:name]).to eq('requester_name')
    end

    it 'transforms values for sources, statuses, dropdowns, multi-selects, and normalizes others' do
      incoming = model_data_for(
        all: [
          { name: 'source', value: 11, field_type: 'system' },
          { name: 'status', value: 22, field_type: 'system' },
          { name: 'priority', value: 401, field_type: 'custom_dropdown' },
          { name: 'ff_col_labels', value: [501, 502], field_type: 'custom_multi_select_dropdown' },
          { name: 'some_text', value: 123, field_type: 'text' },
          { name: 'some_arr', value: [1, 2], field_type: 'text' }
        ]
      )

      out = config.pre_import_hook(incoming)
      all = out[:data][:conditions][:all]

      expect(all[0][:value]).to eq('7')         # source id -> choice_id
      expect(all[1][:value]).to eq('5')         # status id -> status_id
      expect(all[2][:value]).to eq('401')       # dropdown id -> choice.value (config keeps stringified id here)
      expect(all[3][:value]).to eq(%w[D1 D2])   # multi-select -> display_ids
      expect(all[4][:value]).to eq('123')       # normalized integer
      expect(all[5][:value]).to eq(%w[1 2])     # normalized array
    end

    it 'converts integer data_source to bo_* for lookups and normalizes value' do
      incoming = model_data_for(
        all: [
          { name: 'lookup_field', value: 999, field_type: 'custom_lookup', data_source: 12, evaluate_on: 'ticket' }
        ]
      )

      out = config.pre_import_hook(incoming)
      cond = out[:data][:conditions][:all].first

      expect(cond[:value]).to eq('999')         # normalized
      expect(cond[:data_source]).to eq('bo_12') # converted
    end
  end

  describe '#find_model_instance' do
    it 'queries assignment_policies.find_by with expected filters' do
      ap = double('AP')
      expect(workspace).to receive(:assignment_policies).and_return(ap)
      expect(ap).to receive(:find_by)
        .with(workspace_id: 77, api_name: 'abc', module_type: :ticket)
        .and_return(:found)

      fake_config = OpenStruct.new(entity_api_name: 'abc')
      expect(config.find_model_instance(nil, fake_config, 77)).to eq(:found)
    end
  end
  describe '#transform_condition (else on 41)' do
    it 'leaves name unchanged when not Integer and sets value via resolver' do
      cond = { name: 'foo', value: 1, field_type: 'text' }
      expect(config).to receive(:resolve_field_value).with(cond).and_return('1')
      out = config.send(:transform_condition, cond)
      expect(out[:name]).to eq('foo')
      expect(out[:value]).to eq('1')
    end
  end

  describe '#resolve_field_name (elses on 58, 60)' do
    it 'returns field.name for non-complex types' do
      field = double('Field', id: 10, name: 'subject', prefered_ff_col: 'ff_col_subject')
      allow(Workspace.current).to receive(:all_ticket_fields_from_cache).and_return([field])
      condition = { name: 10, field_type: 'text', evaluate_on: 'ticket' }
      expect(config.send(:resolve_field_name, condition)).to eq('subject')
    end

    it 'returns nil when field not found (safe & nil)' do
      allow(Workspace.current).to receive(:all_ticket_fields_from_cache).and_return([])
      condition = { name: 99_999, field_type: 'text', evaluate_on: 'ticket' }
      expect(config.send(:resolve_field_name, condition)).to be_nil
    end
  end

  describe '#resolve_by_field_type (else on 81 -> normalize_value)' do
    it 'normalizes integer and array in else branch' do
      expect(config.send(:resolve_by_field_type, { field_type: 'text', value: 123 })).to eq('123')
      expect(config.send(:resolve_by_field_type, { field_type: 'text', value: [1, 2] })).to eq(%w[1 2])
      expect(config.send(:resolve_by_field_type, { field_type: 'text', value: 'ok' })).to eq('ok')
    end
  end

  describe '#resolve_multi_select_dropdown_value (else chain at 91 -> & and to_s)' do
    it 'returns empty-string placeholder when field or choice missing' do
      # no matching field
      allow(Workspace.current).to receive(:all_ticket_fields_from_cache).and_return([])
      expect(config.send(:resolve_multi_select_dropdown_value, { name: 'ff_col_x', value: [99] })).to eq([''])

      # field found but no matching choice
      field = double('Field', prefered_ff_col: 'ff_col_labels', picklist_values: [])
      allow(Workspace.current).to receive(:all_ticket_fields_from_cache).and_return([field])
      expect(config.send(:resolve_multi_select_dropdown_value, { name: 'ff_col_labels', value: [999] })).to eq([''])
    end
  end

  describe '#resolve_lookup (else on 100 -> normalize_value)' do
    it 'normalizes value without changing non-integer data_source' do
      cond = { field_type: 'custom_lookup', data_source: 'agents', value: [1, 2] }
      expect(config.send(:resolve_lookup, cond)).to eq(%w[1 2])
      expect(cond[:data_source]).to eq('agents')
    end
  end

  describe '#resolve_source_value (nil else at 117 -> to_s on nil)' do
    it 'returns empty string when source not found' do
      allow(Workspace.current).to receive(:ticket_sources_from_cache).and_return([])
      expect(config.send(:resolve_source_value, 999)).to eq('')
    end
  end

  describe '#resolve_status_value (nil else at 123 -> to_s on nil)' do
    it 'returns empty string when status not found' do
      allow(Account.current).to receive(:ticket_status_values_from_cache).and_return([])
      expect(config.send(:resolve_status_value, 999)).to eq('')
    end
  end
  it 'returns nil for complex types when field not found' do
    allow(Workspace.current).to receive(:all_ticket_fields_from_cache).and_return([])
    condition = { name: 102, field_type: 'custom_multi_select_dropdown', evaluate_on: 'ticket' }
    expect(config.send(:resolve_field_name, condition)).to be_nil
  end

  describe '#transform_condition (else when :value key is absent)' do
    it 'does not resolve value and returns condition unchanged' do
      cond = { name: 'foo', field_type: 'text' }
      expect(config).not_to receive(:resolve_field_value)
      out = config.send(:transform_condition, cond.dup)
      expect(out).to eq(cond)
    end
  end
end
