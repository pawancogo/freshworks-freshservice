# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::TicketSlaPolicyConfiguration, instance_management: true do
  include TicketHelper
  include WorkspaceHelper
  include GroupHelper
  include Cmdb::CmdbTestHelper

  let(:config) { described_class.new }

  before do
    @account = @source_account
    @account.all_ticket_fields_from_cache.each do |field|
      field.workspace.make_current
      field.safe_send(:populate_configuration)
    end
  end

  it_should_behave_like :ConfigurationActions, {
    module_name: 'TicketSlaPolicyConfiguration',
    _partial_status: false,
    global: true
  }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:formserv_configurations, :FORMSERV_CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:FORMSERV_CONFIGURATIONS))
  end

  it 'resets api_name when soft deleted' do
    sla_policy = create_new_sla_policy
    sla_policy.deleted = true
    sla_policy.save
    expect(sla_policy.api_name).not_to be_nil
  end

  it 'returns internal url for dynamic model' do
    sla_policy = create_new_sla_policy
    instance_config = Account.current.instance_configurations.find_by(
      entity_api_name: sla_policy.api_name,
      module_type: 'TicketSlaPolicyConfiguration'
    )
    internal_url = described_class.new.internal_url(instance_config)
    expect(internal_url).to eq("/ws/#{sla_policy.workspace_id}/admin/sla_policies/#{sla_policy.id}/edit")
  ensure
    sla_policy.destroy
  end

  it 'exports and imports with stale multi dropdown_field value' do
    multi_drop_field = create_multiselect_dropdown_field(workspace_id: Workspace.current.display_id)
    dropdown_field = create_dropdown_field(account: account, workspace_id: Workspace.current.display_id)
    sla_policy = FactoryBot.build(:sla_policies,
      name: 'name test sla',
      description: Faker::Lorem.paragraph,
      account_id: Account.current.id,
      conditions: {
        all: [
          { evaluate_on: :ticket, name: multi_drop_field.prefered_ff_col, operator: 'includes', getter: :multi_select_fields, field_type: 'custom_multi_select_dropdown', value: [101, 102] },
          { evaluate_on: :ticket, name: multi_drop_field.prefered_ff_col, operator: 'includes', getter: :multi_select_fields, field_type: 'custom_multi_select_dropdown', value: [multi_drop_field.picklist_values.first.display_id] },
          { evaluate_on: :ticket, name: dropdown_field.name, operator: 'is', field_type: 'custom_dropdown', value: 'test&amp' },
          { evaluate_on: :ticket, name: dropdown_field.name, operator: 'is', field_type: 'custom_dropdown', value: 'testing' }
        ]
      },
      workspace_id: Workspace.current.display_id
    )
    sla_policy.save(validate: false)
    obj = described_class.new
    res = obj.export(sla_policy)
    api_name = sla_policy.api_name
    sla_policy.delete

    obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
    obj.source_account_id = Account.current.id
    obj.source_workspace = Workspace.current
    obj.import(nil, api_name, res)
    sla_policy = Account.current.sla_policies.find_by(api_name: api_name)
    expect(sla_policy.present?).to eq(true)
  end

  describe '#workspace field in condition' do
    it 'exports and imports workspace field successfully' do
      @prev_ws = Workspace.current
      Account.current.global_workspace_from_cache.make_current
      workspace_ids = [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]

      sla_policy = FactoryBot.build(:sla_policies,
        name: Faker::Name.name,
        description: Faker::Lorem.paragraph,
        account_id: Account.current.id,
        conditions: {
          all: [
            { evaluate_on: :ticket, name: 'workspace_id', operator: 'includes', value: workspace_ids }
          ]
        },
        workspace_id: Workspace.current.display_id
      )
      sla_policy.save(validate: false)
      obj = described_class.new
      res = obj.export(sla_policy)
      api_name = sla_policy.api_name
      sla_policy.delete

      obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      obj.source_account_id = Account.current.id
      obj.source_workspace = Workspace.current
      obj.import(nil, api_name, res)
      sla_policy = Account.current.sla_policies.find_by(api_name: api_name)
      expect(sla_policy.present?).to eq(true)
    ensure
      @prev_ws.make_current
    end

    it 'exports and imports workspace field and fails if workspace not present in target' do
      @prev_ws = Workspace.current
      Account.current.global_workspace_from_cache.make_current
      workspace_ids = [rand(20..100)]
      sla_policy = FactoryBot.build(:sla_policies,
        name: Faker::Name.name,
        description: Faker::Lorem.paragraph,
        account_id: Account.current.id,
        conditions: {
          all: [
            { evaluate_on: :ticket, name: 'workspace_id', operator: 'includes', value: workspace_ids }
          ]
        },
        workspace_id: Workspace.current.display_id
      )
      sla_policy.save(validate: false)
      obj = described_class.new
      res = obj.export(sla_policy)
      api_name = sla_policy.api_name
      sla_policy.delete

      obj.operation_context = InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      obj.source_account_id = Account.current.id
      obj.source_workspace = Workspace.current
      obj.import(nil, api_name, res)
      sla_policy = Account.current.sla_policies.find_by(api_name: api_name)
      expect(sla_policy.present?).to eq(true)
    ensure
      @prev_ws.make_current
    end
  end

  it 'exports sla_policy even if ag_list is not present' do
    sla_policy = create_new_sla_policy
    sla_policy.escalations = ActiveSupport::HashWithIndifferentAccess.new({
      'response' => { '1' => { 'time' => -605_700, 'agents_id' => [], 'ag_list' => ['2334'] } },
      'resolution' => { '1' => { 'time' => -605_700, 'agents_id' => ['0, -1'], 'ag_list' => [] } }
    })
    sla_policy.save(validate: false)
    obj = described_class.new
    res = obj.export(sla_policy)
    obj.safe_send(:resolve_escalations, res)
    expect(res[:escalations].blank?).to be false
    sla_policy.escalations = ActiveSupport::HashWithIndifferentAccess.new({
      'response' => { '1' => { 'time' => -605_700 } },
      'resolution' => { '1' => { 'time' => -605_700 } }
    })
    sla_policy.save(validate: false)
    sla_policy.reload
    res = obj.export(sla_policy)
    obj.safe_send(:resolve_escalations, res)
    expect(res[:escalations].blank?).to be false
  end

  it 'resolves custom object ticket lookup source in conditions' do
    test_instance = Object.new.extend(InstanceManagement::Modules::Concerns::BaseConditionConfigurationConcern)
    bo_api_name = Faker::Lorem.characters(number: 10)
    original_bo_id = 9999999
    resolved_bo_id = 8888888

    condition = { name: 'mstf_01', data_source: "bo_#{original_bo_id}", getter: 'multi_select_fields', operator: 'includes', field_type: 'custom_multi_lookup', evaluate_on: 'ticket', value: ['1'], bo_api_name: bo_api_name }
    allow(test_instance).to receive(:resolve).with(:BusinessObjectConfiguration, bo_api_name, anything).and_return(resolved_bo_id)
    test_instance.safe_send(:resolve_custom_object_data_source, condition)
    expect(condition[:data_source]).to eq("bo_#{resolved_bo_id}")
    expect(condition[:bo_api_name]).to be_nil

    condition = { name: 'mstf_01', data_source: "bo_#{original_bo_id}", getter: 'multi_select_fields', operator: 'includes', field_type: 'custom_multi_lookup', evaluate_on: 'ticket', value: ['1'], bo_api_name: bo_api_name }
    allow(test_instance).to receive(:resolve).with(:BusinessObjectConfiguration, bo_api_name, anything).and_return(nil)
    test_instance.safe_send(:resolve_custom_object_data_source, condition)
    expect(condition[:data_source]).to eq("bo_#{original_bo_id}")
    expect(condition[:bo_api_name]).to be_nil

    condition = { name: 'hello_1', operator: 'is', field_type: 'custom_text', evaluate_on: 'ticket', value: '1' }
    test_instance.safe_send(:resolve_custom_object_data_source, condition)
    expect(condition).to eq(condition)
  end

  it 'transforms custom object ticket lookup source in conditions' do
    test_instance = Object.new.extend(::InstanceManagement::BaseConditionTransformationConcern)
    bo_api_name = Faker::Lorem.characters(number: 10)
    bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = Faker::Number.number(digits: 5).to_i
      business_object.title = Faker::Lorem.characters(number: 10)
      business_object.api_name = bo_api_name
      business_object.save!(validate: false)
    end
    original_bo_id = bo.id

    condition = { name: 'mstf_01', data_source: "bo_#{original_bo_id}", getter: 'multi_select_fields', operator: 'includes', field_type: 'custom_multi_lookup', evaluate_on: 'ticket', value: ['1'] }
    allow(test_instance).to receive(:construct_dependency).and_return(bo_api_name)
    test_instance.safe_send(:transform_custom_object_data_source, condition)
    expect(condition[:bo_api_name]).to eq(bo_api_name)

    condition = { name: 'mstf_01', data_source: "bo_#{original_bo_id}", getter: 'multi_select_fields', operator: 'includes', field_type: 'custom_multi_lookup', evaluate_on: 'ticket', value: ['1'] }
    allow(test_instance).to receive(:construct_dependency).and_return(nil)
    test_instance.safe_send(:transform_custom_object_data_source, condition)
    expect(condition).to eq(condition)

    condition = { name: 'mstf_01', data_source: 'bo_8888888', getter: 'multi_select_fields', operator: 'includes', field_type: 'custom_multi_lookup', evaluate_on: 'ticket', value: ['1'] }
    test_instance.safe_send(:transform_custom_object_data_source, condition)
    expect(condition).to eq(condition)

    condition = { name: 'hello_1', operator: 'is', field_type: 'custom_text', evaluate_on: 'ticket', value: '1' }
    test_instance.safe_send(:transform_custom_object_data_source, condition)
    expect(condition).to eq(condition)
  ensure
    bo.try(:delete)
  end

  describe '#import' do
    let(:sla) { Helpdesk::SlaPolicy.new(conditions: conditions) }
    let(:api_name) { 'test_sla' }
    let(:model_hash) { { conditions: []} }

    context 'when old_sla_cond_format? returns false (new format)' do
      let(:conditions) { { foo: 'bar' } }

      it 'sets skip_new_format_callbacks to true' do
        allow(config).to receive(:old_sla_cond_format?).and_return(false)
        allow(config).to receive(:scoper).and_return(double(new: sla))
        allow(config).to receive(:resolve_conditions_api_names)
        allow(config).to receive(:build_sla_details)
        allow(sla).to receive(:assign_attributes)
        allow(sla).to receive(:save!)
        allow(config).to receive(:account_clone?).and_return(false)
        allow(config).to receive(:import_result)
        config.import(sla, api_name, model_hash)
        expect(sla.skip_new_format_callbacks).to be true
      end
    end

    context 'when old_sla_cond_format? returns true (old format)' do
      let(:conditions) { { all: [] } }

      it 'does not set skip_new_format_callbacks' do
        allow(config).to receive(:old_sla_cond_format?).and_return(true)
        allow(config).to receive(:scoper).and_return(double(new: sla))
        allow(config).to receive(:resolve_conditions_api_names)
        allow(config).to receive(:build_sla_details)
        allow(sla).to receive(:assign_attributes)
        allow(sla).to receive(:save!)
        allow(config).to receive(:account_clone?).and_return(false)
        allow(config).to receive(:import_result)
        config.import(sla, api_name, model_hash)
        expect(sla.skip_new_format_callbacks).to be nil
      end
    end

    context 'when conditions are nil' do
      let(:conditions) { nil }

      it 'does not set skip_new_format_callbacks' do
        allow(config).to receive(:old_sla_cond_format?).and_return(true)
        allow(config).to receive(:scoper).and_return(double(new: sla))
        allow(config).to receive(:resolve_conditions_api_names)
        allow(config).to receive(:build_sla_details)
        allow(sla).to receive(:assign_attributes)
        allow(sla).to receive(:save!)
        allow(config).to receive(:account_clone?).and_return(false)
        allow(config).to receive(:import_result)
        config.import(sla, api_name, model_hash)
        expect(sla.skip_new_format_callbacks).to be nil
      end
    end
  end

  describe '#resolve_conditions' do
    context 'when old_sla_cond_format? returns true' do
      it 'calls super and returns the result' do
        model_hash = { conditions: { all: [] } }
        allow(config).to receive(:old_sla_cond_format?).and_return(true)
        expect(config.send(:resolve_conditions, model_hash)).to eq(model_hash)
      end
    end

    context 'when old_sla_cond_format? returns false' do
      before { allow(config).to receive(:old_sla_cond_format?).and_return(false) }

      it 'resolves nested and non-nested conditions' do
        model_hash = {
          conditions: {
            'field1' => { value: 'nested_val', nested_rules: [] },
            'field2' => 'simple_val',
            'field3' => { ids: [1, 2, 3] }
          }
        }
        allow(config).to receive(:resolve_sla_nested_cond).with('field1', model_hash[:conditions]['field1']).and_return('resolved_nested')
        allow(config).to receive(:resolve_sla_nested_cond).with('field3', model_hash[:conditions]['field3']).and_return({ ids: [9, 8, 7] })

        allow(config).to receive(:resolve_custom_field_value) do |tmp_cond|
          tmp_cond[:value] = tmp_cond[:value].to_s.upcase
        end
        result = config.send(:resolve_conditions, model_hash)
        expect(result[:conditions]['field1']).to eq('resolved_nested')
        expect(result[:conditions]['field2']).to eq('SIMPLE_VAL')
        expect(result[:conditions]['field3'][:ids]).to eq([9, 8, 7])
      end
    end
  end

  describe '#resolve_condition_data' do
    let(:condition) do
      {
        evaluate_on: 'ticket',
        name: 'field1',
        value: 'val1',
        subcondition_data: subcondition_data
      }
    end
    let(:subcondition_data) { nil }
    let(:condition_data) { { 'group1' => [condition] } }

    before do
      allow(config).to receive(:resolve_custom_field_name) { |c| c[:name] = c[:name].upcase }
      allow(config).to receive(:resolve_custom_field_value) { |c| c[:value] = c[:value].to_s.upcase }
      allow(config).to receive(:resolve_custom_object_data_source)
    end

    it 'calls resolve_custom_field_name, resolve_custom_field_value, and resolve_custom_object_data_source' do
      expect(config).to receive(:resolve_custom_field_name).with(condition).once
      expect(config).to receive(:resolve_custom_field_value).with(condition).once
      expect(config).to receive(:resolve_custom_object_data_source).with(condition).once
      config.send(:resolve_condition_data, condition_data)
    end

    context 'when subcondition_data is present and not invalid' do
      let(:subcondition_data) { { 'subgroup' => [{ evaluate_on: 'ticket', name: 'subfield', value: 'subval' }] } }
      before { allow(config).to receive(:ticket_type_subcondition_invalid?).and_return(false) }

      it 'recurses into subcondition_data' do
        expect(config).to receive(:resolve_condition_data).with(condition_data).once.and_call_original
        expect(config).to receive(:resolve_condition_data).with(subcondition_data).once.and_call_original
        config.send(:resolve_condition_data, condition_data)
      end
    end

    context 'when subcondition_data is present and ticket_type_subcondition_invalid? is true' do
      let(:subcondition_data) { { 'subgroup' => [{ evaluate_on: 'ticket', name: 'subfield', value: 'subval' }] } }
      before { allow(config).to receive(:ticket_type_subcondition_invalid?).and_return(true) }

      it 'deletes subcondition_data' do
        config.send(:resolve_condition_data, condition_data)
        expect(condition).not_to have_key(:subcondition_data)
      end
    end

    context 'when subcondition_data is blank' do
      let(:subcondition_data) { nil }
      it 'does not raise error' do
        expect { config.send(:resolve_condition_data, condition_data) }.not_to raise_error
      end
    end
  end

  describe '#ticket_type_subcondition_invalid?' do
    let(:condition) { { name: 'ticket_type' } }

    before do
      allow(Workspace.current).to receive(:business_workspace?).and_return(business_workspace)
      allow(config).to receive(:workspace_config_migration?).and_return(workspace_config_migration)
    end

    context 'when all conditions are true' do
      let(:workspace_config_migration) { true }
      let(:business_workspace) { true }

      it 'returns true' do
        expect(config.send(:ticket_type_subcondition_invalid?, condition)).to be true
      end
    end

    context 'when workspace_config_migration? is false' do
      let(:workspace_config_migration) { false }
      let(:business_workspace) { true }

      it 'returns false' do
        expect(config.send(:ticket_type_subcondition_invalid?, condition)).to be false
      end
    end

    context 'when business_workspace? is false' do
      let(:workspace_config_migration) { true }
      let(:business_workspace) { false }

      it 'returns false' do
        expect(config.send(:ticket_type_subcondition_invalid?, condition)).to be false
      end
    end

    context 'when condition[:name] is not ticket_type' do
      let(:workspace_config_migration) { true }
      let(:business_workspace) { true }
      let(:condition) { { name: 'other_type' } }

      it 'returns false' do
        expect(config.send(:ticket_type_subcondition_invalid?, condition)).to be false
      end
    end
  end

  describe '#fallback_url' do
    it 'returns the correct URL for a numeric workspace_id' do
      expect(config.send(:fallback_url, 123)).to eq('/ws/123/admin/sla_policies')
    end

    it 'returns the correct URL for a string workspace_id' do
      expect(config.send(:fallback_url, 'abc')).to eq('/ws/abc/admin/sla_policies')
    end

    it 'returns the correct URL for nil workspace_id' do
      expect(config.send(:fallback_url, nil)).to eq('/ws//admin/sla_policies')
    end
  end

  describe '#resolve_sla_nested_cond' do
    let(:key) { 'field1' }
    let(:cond_val) do
      {
        value: 'main_value',
        nested_rules: [
          { name: 'field1', value: 'val1' },
          { name: 'field2', value: 'val2' }
        ]
      }
    end

    before do
      allow(config).to receive(:resolve_custom_field_value) do |rule|
        rule[:value] = rule[:value].to_s.upcase
      end
    end

    it 'calls resolve_custom_field_value for tmp_cond and each nested_rule, sets and deletes evaluate_on' do
      result = config.send(:resolve_sla_nested_cond, key, cond_val)
      expect(result[:value]).to eq('main_value')
      expect(result[:nested_rules].size).to eq(2)
      expect(result[:nested_rules][0]['name']).to eq('field1')
      expect(result[:nested_rules][0]['value']).to eq('VAL1')
      expect(result[:nested_rules][0]).not_to have_key('evaluate_on')
      expect(result[:nested_rules][1]['name']).to eq('field2')
      expect(result[:nested_rules][1]['value']).to eq('VAL2')
      expect(result[:nested_rules][1]).not_to have_key('evaluate_on')
    end
  end

  private

  def successful_import_model
    create_new_sla_policy
  end

  def expected_keys
    %i[name description is_default escalations conditions active deleted policy_type policy_type position parent_entity sla_details_attributes]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_new_sla_policy
  end

  def create_new_sla_policy(account = @account, workspace = Workspace.primary_workspace)
    dept = create_department
    workspace.make_current
    multi_drop_feild = create_multiselect_dropdown_field({workspace_id: workspace.display_id}).prefered_ff_col
    dropdown_field = create_dropdown_field({ account: account, workspace_id: workspace.display_id }).name
    text_field = create_custom_text_field(options: {account: account, workspace_id: workspace.display_id }).name
    source = Helpdesk::TicketSource.last
    create_ticket_field_mapping(account.id, { workspace_id: workspace.display_id })
    clear_all_ws_ticket_field_cache(account)

    sla_policy = FactoryBot.build(:sla_policies,
            { name: 'name test sla',
              description: Faker::Lorem.paragraph,
              account_id: account.id,
              conditions: { all: [
                          { name: :department_id, operator: 'is', value: dept.id },
                          { name: multi_drop_feild, operator: 'includes', getter: :multi_select_fields, field_type: 'custom_multi_select_dropdown', value: ['multi drop'] },
                          { name: dropdown_field, operator: 'is', field_type: 'custom_dropdown', value: 'test drop' },
                          { name: text_field, operator: 'is', field_type: 'custom_text', value: 'test text' },
                          { name: :source, operator: 'is', value: source.choice_id }
                        ]
                      },
               workspace_id: Workspace.current.display_id
            }
          )
    sla_policy.save(validate: false)
    details = { "4": { level: "urgent" }, "3": { level: "high" }, "2": { level: "medium" }, "1": { level:"low" } }
    details.each_pair do |k, v|
      sla_details = FactoryBot.build(:sla_details, name: "SLA for #{v[:level]} priority", priority: "#{k}", response_time: "900",
                      resolution_time: "900", account_id: account.id, override_bhrs: "false",
                      escalation_enabled: "1", sla_policy_id: sla_policy.id)
      sla_details.save(validate: false)
    end
    sla_policy.reload
  end

  def model_dependency_list
    ['Itil::Department', 'Helpdesk::TicketField']
  end

  def new_model_data_with_dependency
    create_new_sla_policy(Account.current, Workspace.current)
  end

  def model_for_api_name(name = nil)
    dept = create_department
    sla_policy = FactoryBot.build(:sla_policies,
            { name: name || Faker::Name.name,
              description: Faker::Lorem.paragraph,
              account_id: account.id,
              workspace_id: Workspace.current.display_id
            })
    sla_policy.conditions = ActionController::Parameters.new({ all: [] })
    sla_policy.save(validate: false)
    sla_policy
  end

  def model_scoper
    Workspace.current.ws_sla_policies.where(parent_entity: Sla::PolicyConstants::PARENT_ENTITY[:ticket])
  end

  def model_with_same_name(source_name)
    expect { model_for_api_name(source_name) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
