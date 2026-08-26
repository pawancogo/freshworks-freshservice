# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/show_business_rule/meta_data_builder"

RSpec.describe ItilBusinessRule::Services::ShowBusinessRule::MetaDataBuilder, type: :unit do
  let(:meta_fields_list) { %w[assets vendors owner_id requester_id reporting_manager_id department_id] }

  let(:business_rule) do
    double('BusinessRule',
      condition_data: {
        'all' => [ { 'name' => 'owner_id', 'value' => ['10'] }, { 'name' => 'requester_id', 'value' => ['11'] } ],
        'any' => nil
      },
      action_data: {
        'action' => [
          { 'name' => ['assets'], 'values' => [1, 2] },
          { 'name' => ['vendors'], 'values' => [3] },
          { 'name' => ['department_id'], 'values' => [5] }
        ]
      }
    ).tap do |br|
      allow(br).to receive(:workspace_id).and_return(7)
      allow(br).to receive(:try) do |method_name|
        (method_name == :workspace_id) ? 7 : nil
      end
    end
  end

  let(:entity_meta_class) { class_double('ItilBusinessRule::Services::ShowBusinessRule::EntityMetaData').as_stubbed_const }

  before do
    # Constants used by builder
    stub_const('ItilBusinessRule::Constants::LOOKUP_FIELDS', %w[assets vendors])
    stub_const('ItilBusinessRule::Constants::AUTOCOMPLETE_FIELD_LIST', %w[department_id])

    # External lookup services
    cfg_items = class_double('ConfigItems::Services::PublicInterface').as_stubbed_const
    vendors = class_double('Vendors::Services::PublicInterface').as_stubbed_const
    allow(cfg_items).to receive_message_chain(:new, :config_items_name_by_id).and_return({ 1 => 'A', 2 => 'B' })
    allow(vendors).to receive_message_chain(:new, :vendors_name_by_id).and_return({ 3 => 'V' })

    users = class_double('Users::Services::PublicInterface').as_stubbed_const
    # First call: agents_name_by_id, Second and third: users_name_by_id
    inst_agents = instance_double('Users::Services::PublicInterface')
    inst_req = instance_double('Users::Services::PublicInterface')
    inst_mgr = instance_double('Users::Services::PublicInterface')
    allow(users).to receive(:new).and_return(inst_agents, inst_req, inst_mgr)
    allow(inst_agents).to receive(:agents_name_by_id).with([10]).and_return({ 10 => 'Owner' })
    allow(inst_req).to receive(:users_name_by_id).with([11]).and_return({ 11 => 'Req' })
    allow(inst_mgr).to receive(:users_name_by_id).with([12]).and_return({ 12 => 'Mgr' })

    # Entity meta data details
    allow(entity_meta_class).to receive(:new).and_return(double(detailed_info: {
      assets: { 1 => { name: 'A' }, 2 => { name: 'B' } },
      vendors: { 3 => { name: 'V' } },
      department_id: { 5 => { name: 'Dept' } }
    }))
  end

  describe '#meta_info' do
    it 'returns empty meta when condition_data is blank' do
      br = double('BusinessRule', condition_data: {}, action_data: { 'action' => [] })
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: br, entity_meta_data_class: entity_meta_class)
      expect(builder.meta_info).to eq({ meta: {} })
    end

    it 'builds meta with lookup data, user metadata, workspace and entity_data' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      meta_info = builder.meta_info
      meta = meta_info[:meta]
      expect(meta[:assets]).to eq({ 1 => 'A', 2 => 'B' })
      expect(meta[:vendors]).to eq({ 3 => 'V' })
      expect(meta[:responder_id]).to eq({ 10 => 'Owner' })
      expect(meta[:requester_id]).to eq({ 11 => 'Req' })
      expect(meta[:workspace_id]).to eq(7)
      expect(meta[:entity_data]).to be_a(Hash)
      expect(meta[:department_id]).to eq({ 5 => 'Dept' })
    end
  end

  describe 'private helpers' do
    it 'prefers condition_data.any over .all when any is present' do
      br = double('BusinessRule',
        condition_data: {
          'all' => [ { 'name' => 'owner_id', 'value' => ['10'] } ],
          'any' => [ { 'name' => 'owner_id', 'value' => ['12'] } ]
        },
        action_data: { 'action' => [] }
      )
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: br, entity_meta_data_class: entity_meta_class)
      values = builder.send(:extract_field_values)
      expect(values['owner_id']).to eq([12])
    end

    it 'uses empty arrays when no conditions/actions present' do
      br = double('BusinessRule', condition_data: {}, action_data: {})
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: br, entity_meta_data_class: entity_meta_class)
      values = builder.send(:extract_field_values)
      meta_fields_list.each do |field|
        expect(values[field]).to eq([])
      end
    end

    it 'extract_condition_values matches using data_source key' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      values = { 'vendors' => [] }
      condition_array = [ { 'data_source' => 'vendors', 'value' => ['3'] } ]
      builder.send(:extract_condition_values, condition_array, 'vendors', values)
      expect(values['vendors']).to eq(['3'])
    end

    it 'extract_action_values matches using data_source key' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      values = { 'assets' => [] }
      # Include name to avoid nil access in implementation (left operand evaluated first)
      action_array = [ { 'name' => ['ignore'], 'data_source' => 'assets', 'values' => [9] } ]
      builder.send(:extract_action_values, action_array, 'assets', values)
      expect(values['assets']).to eq([9])
    end

    it 'load_lookup_fields sets keys only when values present' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      builder.instance_variable_set(:@meta_data, { meta: {} })
      builder.send(:load_lookup_fields, { 'assets' => [1, 2], 'vendors' => [] })
      meta = builder.instance_variable_get(:@meta_data)[:meta]
      expect(meta[:assets]).to eq({ 1 => 'A', 2 => 'B' })
      expect(meta).not_to have_key(:vendors)
    end

    it 'load_lookup_fields does not set assets when values are blank' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      builder.instance_variable_set(:@meta_data, { meta: {} })
      builder.send(:load_lookup_fields, { 'assets' => [], 'vendors' => [3] })
      meta = builder.instance_variable_get(:@meta_data)[:meta]
      expect(meta).not_to have_key(:assets)
      expect(meta[:vendors]).to eq({ 3 => 'V' })
    end

    it 'load_user_metadata merges nil when ids absent' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      builder.instance_variable_set(:@meta_data, { meta: {} })
      builder.send(:load_user_metadata, {})
      meta = builder.instance_variable_get(:@meta_data)[:meta]
      expect(meta[:responder_id]).to be_nil
      expect(meta[:requester_id]).to be_nil
      expect(meta[:reporting_manager_id]).to be_nil
    end

    it 'load_user_metadata falls back to responder_id when owner_id missing' do
      users = Users::Services::PublicInterface
      inst_agents = instance_double('Users::Services::PublicInterface')
      inst_req = instance_double('Users::Services::PublicInterface')
      inst_mgr = instance_double('Users::Services::PublicInterface')
      allow(users).to receive(:new).and_return(inst_agents, inst_req, inst_mgr)
      allow(inst_agents).to receive(:agents_name_by_id).with([22]).and_return({ 22 => 'Responder' })
      allow(inst_req).to receive(:users_name_by_id).with(nil).and_return(nil)
      allow(inst_mgr).to receive(:users_name_by_id).with(nil).and_return(nil)

      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      builder.instance_variable_set(:@meta_data, { meta: {} })
      builder.send(:load_user_metadata, { 'responder_id' => [22] })
      meta = builder.instance_variable_get(:@meta_data)[:meta]
      expect(meta[:responder_id]).to eq({ 22 => 'Responder' })
    end

    it 'load_user_metadata sets managers when reporting_manager_id present' do
      users = Users::Services::PublicInterface
      inst_mgr = instance_double('Users::Services::PublicInterface')
      # Only one call happens to .new, for managers
      allow(users).to receive(:new).and_return(inst_mgr)
      allow(inst_mgr).to receive(:users_name_by_id).with([12]).and_return({ 12 => 'Mgr' })

      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      builder.instance_variable_set(:@meta_data, { meta: {} })
      builder.send(:load_user_metadata, { 'reporting_manager_id' => [12] })
      meta = builder.instance_variable_get(:@meta_data)[:meta]
      expect(meta[:reporting_manager_id]).to eq({ 12 => 'Mgr' })
    end

    it 'update_existing_meta_for_lookup_fields maps names for autocomplete keys' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      builder.instance_variable_set(:@meta_data, { meta: {} })
      builder.send(:update_existing_meta_for_lookup_fields, { department_id: { 5 => { name: 'Dept' } } })
      meta = builder.instance_variable_get(:@meta_data)[:meta]
      expect(meta[:department_id]).to eq({ 5 => 'Dept' })
    end

    it 'does not update meta when autocomplete key missing in entity meta' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      builder.instance_variable_set(:@meta_data, { meta: {} })
      builder.send(:update_existing_meta_for_lookup_fields, {})
      meta = builder.instance_variable_get(:@meta_data)[:meta]
      expect(meta).not_to have_key(:department_id)
    end

    it 'extract_field_values collects ids from conditions and actions and casts to integers' do
      builder = described_class.new(meta_fields_list: meta_fields_list, business_rule_config: business_rule, entity_meta_data_class: entity_meta_class)
      values = builder.send(:extract_field_values)
      expect(values['assets']).to eq([1, 2])
      expect(values['vendors']).to eq([3])
      expect(values['owner_id']).to eq([10])
      expect(values['requester_id']).to eq([11])
      expect(values['department_id']).to eq([5])
    end
  end
end
