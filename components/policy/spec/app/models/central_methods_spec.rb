# frozen_string_literal: true

require_relative '../../spec_helper'

class PolicyChangeRiskPolicyCentralMethodsSpecHelper
  include Policy::Change::RiskPolicy::CentralMethods

  def account
    Account.current
  end
end

RSpec.describe Policy::Change::RiskPolicy::CentralMethods, type: :model do
  let(:instance) { PolicyChangeRiskPolicyCentralMethodsSpecHelper.new }

  before do
    allow(Sharding).to receive(:run_on_replica).and_yield
  end

  describe '#parse_model_changes' do
    it 'returns changes unchanged when condition_data and action_data are absent' do
      changes = { name: [nil, 'policy-1'] }
      expect(instance.parse_model_changes(changes)).to eq(changes)
    end

    it 'enriches old and new condition_data when condition_data is present' do
      condition_old = { all: [] }
      condition_new = { all: [] }
      changes = { condition_data: [condition_old, condition_new] }

      result = instance.parse_model_changes(changes.deep_dup)

      expect(result[:condition_data]).to eq([condition_old, condition_new])
    end

    it 'enriches old and new action_data when action_data is present' do
      action_old = { weightable_distribution: 1, risk_assessment_sources: {} }
      action_new = { weightable_distribution: 1, risk_assessment_sources: {} }
      changes = { action_data: [action_old, action_new] }

      result = instance.parse_model_changes(changes.deep_dup)

      expect(result[:action_data]).to eq([action_old, action_new])
    end

    it 'enriches both condition_data and action_data when both keys are present' do
      changes = {
        condition_data: [{ all: [] }, { all: [] }],
        action_data: [
          { risk_assessment_sources: {} },
          { risk_assessment_sources: {} }
        ]
      }

      result = instance.parse_model_changes(changes.deep_dup)

      expect(result[:condition_data]).to be_present
      expect(result[:action_data]).to be_present
    end

    it 'accepts JSON string condition_data and returns JSON strings when input was string' do
      json_old = { all: [] }.to_json
      json_new = { any: [] }.to_json
      changes = { condition_data: [json_old, json_new] }

      result = instance.parse_model_changes(changes)

      expect(result[:condition_data][0]).to be_a(String)
      expect(result[:condition_data][1]).to be_a(String)
    end

    it 'adds labels for default_priority via constant lists' do
      allow(Itil::ChangeConstants).to receive(:priorities_list_name).and_return([[1, 'High'], [2, 'Medium']])

      condition_new = {
        all: [
          {
            name: 'priority',
            operator: 'is',
            value: '1',
            evaluate_on: 'change',
            field_type: 'default_priority'
          }
        ]
      }
      changes = { condition_data: [nil, condition_new] }
      result = instance.parse_model_changes(changes)

      entry = result[:condition_data][1][:all][0]
      expect(entry[:label]).to eq(['High'])
    end
  end

  describe '#enrich_condition_data (private)' do
    it 'returns early when parsed root is not a hash' do
      json_array = [1, 2, 3].to_json
      expect(instance.send(:enrich_condition_data, json_array)).to eq([1, 2, 3])
    end

    it 'skips non-array all/any branches so entries stay empty' do
      data = { all: 'not-an-array', any: 123 }
      expect(instance.send(:enrich_condition_data, data)).to eq(data)
    end
  end

  describe '#enrich_action_data (private)' do
    it 'returns data when blank or not a hash' do
      expect(instance.send(:enrich_action_data, nil)).to be_nil
      expect(instance.send(:enrich_action_data, [])).to eq([])
    end

    it 'returns data when risk_assessment_sources is not a hash' do
      payload = { risk_assessment_sources: [] }
      expect(instance.send(:enrich_action_data, payload)).to eq(payload)
    end

    it 'sets risk_profile label when a matching risk profile exists' do
      rp = instance_double('RiskProfiles::RiskProfile', name: 'Named RP')
      allow(Account.current).to receive_message_chain(:risk_profiles, :find_by).with(id: 42).and_return(rp)

      payload = {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 42, weight: 50 }
        }
      }
      instance.send(:enrich_action_data, payload)

      expect(payload[:risk_assessment_sources][:risk_profile][:label]).to eq('Named RP')
    end

    it 'does not set risk_profile label when id is blank' do
      payload = {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: nil, weight: 50 }
        }
      }
      instance.send(:enrich_action_data, payload)

      expect(payload[:risk_assessment_sources][:risk_profile]).not_to include(:label)
    end

    it 'does not set risk_profile label when find_by returns no record' do
      allow(Account.current).to receive_message_chain(:risk_profiles, :find_by).with(id: 999).and_return(nil)
      payload = {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 999, weight: 50 }
        }
      }
      instance.send(:enrich_action_data, payload)

      expect(payload[:risk_assessment_sources][:risk_profile]).not_to include(:label)
    end

    it 'sets survey label to the stringified survey id' do
      payload = {
        risk_assessment_sources: {
          survey: { enabled: true, id: 99, weight: 10 }
        }
      }
      instance.send(:enrich_action_data, payload)

      expect(payload[:risk_assessment_sources][:survey][:label]).to eq('99')
    end

    it 'does not set survey label when id is blank' do
      payload = {
        risk_assessment_sources: {
          survey: { enabled: false, id: nil, weight: 0 }
        }
      }
      instance.send(:enrich_action_data, payload)

      expect(payload[:risk_assessment_sources][:survey]).not_to include(:label)
    end

    it 'skips nested hashes that are not Hash (risk_profile / survey)' do
      payload = {
        risk_assessment_sources: {
          risk_profile: 'invalid',
          survey: []
        }
      }
      expect { instance.send(:enrich_action_data, payload) }.not_to raise_error
      expect(payload[:risk_assessment_sources][:risk_profile]).to eq('invalid')
    end

    it 'parses JSON string action_data then enriches (string input branch)' do
      json = {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 42, weight: 50 }
        }
      }.to_json
      rp = instance_double('RiskProfiles::RiskProfile', name: 'Named RP')
      allow(Account.current).to receive_message_chain(:risk_profiles, :find_by).with(id: 42).and_return(rp)

      result = instance.send(:enrich_action_data, json)

      expect(result[:risk_assessment_sources][:risk_profile][:label]).to eq('Named RP')
    end

    it 'runs JSON string action_data through parse_model_changes enrich path' do
      json_old = { risk_assessment_sources: {} }.to_json
      json_new = {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 99, weight: 100 }
        }
      }.to_json
      rp = instance_double('RiskProfiles::RiskProfile', name: 'RP99')
      allow(Account.current).to receive_message_chain(:risk_profiles, :find_by).with(id: 99).and_return(rp)

      changes = { action_data: [json_old, json_new] }
      result = instance.parse_model_changes(changes)

      expect(result[:action_data][1][:risk_assessment_sources][:risk_profile][:label]).to eq('RP99')
    end
  end

  describe '#collect_table_to_ids_hash (private)' do
    it 'skips entries whose field_type is not in META_FIELDS (next unless table)' do
      hash = instance.send(:collect_table_to_ids_hash, [
        { field_type: 'default_priority', value: '1' }
      ])
      expect(hash).to eq({})
    end

    it 'aggregates scalar and array values into table_to_ids_hash' do
      hash = instance.send(:collect_table_to_ids_hash, [
        { field_type: 'default_group', value: '10' },
        { field_type: 'default_group', value: %w[11 12] }
      ])
      expect(hash[:groups]).to contain_exactly(10, 11, 12)
    end

    it 'drops nil values before accumulating ids' do
      hash = instance.send(:collect_table_to_ids_hash, [
        { field_type: 'default_agent', value: [nil, '7'] }
      ])
      expect(hash[:users]).to eq([7])
    end
  end

  describe '#resolve_table_ids_to_name_hash (private)' do
    it 'skips tables whose id list is blank after uniq (next if ids.blank?)' do
      table_to_ids = { groups: [] }
      result = instance.send(:resolve_table_ids_to_name_hash, table_to_ids)
      expect(result).to eq({})
    end

    it 'loads names from account associations for non-empty id lists' do
      scope = instance_double('ActiveRecord::Relation')
      row = double(id: 9, name: 'Nine')
      allow(Account.current).to receive(:safe_send).with(:groups).and_return(scope)
      allow(scope).to receive(:where).with(id: [9]).and_return(scope)
      allow(scope).to receive(:select).with('id, name').and_return(scope)
      allow(scope).to receive(:each).and_yield(row)

      table_to_ids = { groups: [9] }
      result = instance.send(:resolve_table_ids_to_name_hash, table_to_ids)
      expect(result[[:groups, 9]]).to eq('Nine')
    end
  end

  describe '#enrich_entry (private)' do
    it 'returns immediately when value is nil or blank' do
      entry_nil = { field_type: 'default_priority', value: nil }
      instance.send(:enrich_entry, entry_nil, {})
      expect(entry_nil).not_to include(:label)

      entry_blank = { field_type: 'default_priority', value: '' }
      instance.send(:enrich_entry, entry_blank, {})
      expect(entry_blank).not_to include(:label)
    end

    it 'uses array and scalar value paths when building labels' do
      allow(Itil::ChangeConstants).to receive(:priorities_list_name).and_return([[1, 'A'], [2, 'B']])

      entry_scalar = { field_type: 'default_priority', value: '1' }
      instance.send(:enrich_entry, entry_scalar, {})
      expect(entry_scalar[:label]).to eq(['A'])

      entry_array = { field_type: 'default_priority', value: %w[1 2] }
      instance.send(:enrich_entry, entry_array, {})
      expect(entry_array[:label]).to eq(%w[A B])
    end

    it 'does not set label when every resolve_label returns nil (labels.present? is false)' do
      allow(Itil::ChangeConstants).to receive(:priorities_list_name).and_return([])
      entry = { field_type: 'default_priority', value: '999' }
      instance.send(:enrich_entry, entry, {})
      expect(entry).not_to include(:label)
    end
  end

  describe '#resolve_label (private)' do
    it 'returns nil when val is blank' do
      expect(instance.send(:resolve_label, 'default_priority', '', {}, {})).to be_nil
    end

    it 'resolves META_FIELDS using table_ids_to_name_hash from batch resolution' do
      table_ids = { [:groups, 5] => 'Support Group' }
      expect(instance.send(:resolve_label, 'default_group', '5', table_ids, {})).to eq('Support Group')
    end

    it 'returns nil when field_type does not match meta, constant list, or lookup' do
      expect(instance.send(:resolve_label, 'unknown_field', '1', {}, {})).to be_nil
    end

    it 'resolves custom_lookup via resolve_standard_lookup_label when data_source is numeric' do
      # Uses real LookupFields::Constants::ACCOUNT_ASSOCIATIONS_BY_KEY (frozen); e.g. 3 => :users
      users_scope = instance_double('ActiveRecord::Relation')
      record = double(name: 'Lookup Name')
      allow(Account.current).to receive(:safe_send).with(:users).and_return(users_scope)
      allow(users_scope).to receive(:find_by).with(id: 44).and_return(record)

      entry = {
        field_type: 'custom_lookup',
        name: 'cf_lookup',
        data_source: '3',
        value: '44'
      }
      expect(instance.send(:resolve_label, 'custom_lookup', '44', {}, entry)).to eq('Lookup Name')
    end

    it 'resolves custom_multi_lookup via resolve_lookup_label' do
      users_scope = instance_double('ActiveRecord::Relation')
      record = double(name: 'Multi resolved')
      allow(Account.current).to receive(:safe_send).with(:users).and_return(users_scope)
      allow(users_scope).to receive(:find_by).with(id: 8).and_return(record)

      entry = {
        field_type: 'custom_multi_lookup',
        name: 'ml',
        data_source: '3',
        value: '8'
      }
      expect(instance.send(:resolve_label, 'custom_multi_lookup', '8', {}, entry)).to eq('Multi resolved')
    end

    it 'routes custom_lookup with bo_ data_source through resolve_bo_lookup_label' do
      field = instance_double('Itil::ChangeField', bo_id: 9, prefered_ff_col: 'bo_x', name: 'bo_x')
      allow(Account.current).to receive(:change_fields_from_cache).and_return([field])
      allow(instance).to receive(:bo_source_values).with(9, '2').and_return([%w[k v]])

      entry = {
        field_type: 'custom_lookup',
        name: 'bo_x',
        data_source: 'bo_123',
        value: '2'
      }
      expect(instance.send(:resolve_label, 'custom_lookup', '2', {}, entry)).to eq('v')
    end
  end

  describe '#resolve_lookup_label (private)' do
    it 'rescues StandardError from nested resolution and returns val.to_s' do
      entry = { data_source: '3', name: 'any_field' }
      allow(instance).to receive(:resolve_standard_lookup_label).and_raise(StandardError.new('lookup failed'))

      expect(instance.send(:resolve_lookup_label, entry, '88')).to eq('88')
    end
  end

  describe '#resolve_bo_lookup_label (private)' do
    it 'returns val.to_s when the change field has no bo_id' do
      field = instance_double('Itil::ChangeField', bo_id: nil, prefered_ff_col: 'nf', name: 'nf')
      allow(Account.current).to receive(:change_fields_from_cache).and_return([field])
      entry = { name: 'nf', data_source: 'bo_1' }
      expect(instance.send(:resolve_bo_lookup_label, entry, '42')).to eq('42')
    end

    it 'returns val.to_s when no change field matches' do
      allow(Account.current).to receive(:change_fields_from_cache).and_return([])
      entry = { name: 'missing', data_source: 'bo_1' }
      expect(instance.send(:resolve_bo_lookup_label, entry, '7')).to eq('7')
    end

    it 'uses the non-array branch of bo_source_values (to_s.presence)' do
      field = instance_double('Itil::ChangeField', bo_id: 4, prefered_ff_col: 'bo_f', name: 'bo_f')
      allow(Account.current).to receive(:change_fields_from_cache).and_return([field])
      allow(instance).to receive(:bo_source_values).with(4, '9').and_return('FromBo')
      entry = { name: 'bo_f', data_source: 'bo_x' }
      expect(instance.send(:resolve_bo_lookup_label, entry, '9')).to eq('FromBo')
    end

    it 'falls back to val when array result has no first.last' do
      field = instance_double('Itil::ChangeField', bo_id: 4, prefered_ff_col: 'bo_f', name: 'bo_f')
      allow(Account.current).to receive(:change_fields_from_cache).and_return([field])
      allow(instance).to receive(:bo_source_values).with(4, '9').and_return([[]])
      entry = { name: 'bo_f', data_source: 'bo_x' }
      expect(instance.send(:resolve_bo_lookup_label, entry, '9')).to eq('9')
    end

    it 'falls back to val when bo_source_values returns [] so result.first is nil' do
      field = instance_double('Itil::ChangeField', bo_id: 4, prefered_ff_col: 'bo_f', name: 'bo_f')
      allow(Account.current).to receive(:change_fields_from_cache).and_return([field])
      allow(instance).to receive(:bo_source_values).with(4, '9').and_return([])
      entry = { name: 'bo_f', data_source: 'bo_x' }
      expect(instance.send(:resolve_bo_lookup_label, entry, '9')).to eq('9')
    end
  end

  describe '#resolve_standard_lookup_label (private)' do
    it 'returns val.to_s when find_by returns no record' do
      users_scope = instance_double('ActiveRecord::Relation')
      allow(Account.current).to receive(:safe_send).with(:users).and_return(users_scope)
      allow(users_scope).to receive(:find_by).with(id: 9999).and_return(nil)

      expect(instance.send(:resolve_standard_lookup_label, '3', '9999')).to eq('9999')
    end

    it 'returns val when data_source does not map to an association' do
      expect(instance.send(:resolve_standard_lookup_label, '0', '123')).to eq('123')
    end
  end

  describe '#default_value_list (private)' do
    it 'covers default_status, default_impact, default_risk, default_change_type, and the else branch' do
      allow(Itil::Status).to receive(:itil_status_names_as_hash_from_cache).with(Account.current, 'change').and_return({ 1 => 'Open' })
      expect(instance.send(:default_value_list, 'default_status')).to eq({ 1 => 'Open' })

      allow(Itil::ChangeConstants).to receive(:impact_list_name).and_return([[1, 'Low']])
      expect(instance.send(:default_value_list, 'default_impact')).to eq({ 1 => 'Low' })

      allow(Itil::ChangeConstants).to receive(:risk_list_name).and_return([[2, 'Med']])
      expect(instance.send(:default_value_list, 'default_risk')).to eq({ 2 => 'Med' })

      allow(Itil::ChangeConstants).to receive(:change_type_list_name).and_return([[3, 'Std']])
      expect(instance.send(:default_value_list, 'default_change_type')).to eq({ 3 => 'Std' })

      expect(instance.send(:default_value_list, 'unknown_field_for_else')).to eq({})
    end
  end

  describe '#resolve_from_constant_list (private)' do
    it 'delegates to default_value_list for each constant-list field type' do
      allow(Itil::ChangeConstants).to receive(:priorities_list_name).and_return([[5, 'P5']])
      expect(instance.send(:resolve_from_constant_list, 'default_priority', '5')).to eq('P5')
    end
  end
end

RSpec.describe Policy::Change::RiskPolicy, type: :model do
  describe '#merge_policy_detail_changes_into_central_changes' do
    it 'returns early when policy_detail is nil without changing @central_changes' do
      policy = described_class.allocate
      policy.instance_variable_set(:@central_changes, { name: %w[old new] })
      allow(policy).to receive(:policy_detail).and_return(nil)

      policy.send(:merge_policy_detail_changes_into_central_changes)

      expect(policy.instance_variable_get(:@central_changes)).to eq({ name: %w[old new] })
    end
  end
end
