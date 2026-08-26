# frozen_string_literal: true

require 'spec_helper'

IM = InstanceManagement::InternalInstanceConfig::Constants unless defined?(IM)

RSpec.describe Catalog::ItemTransformer, type: :blueprint do

  let(:organisation) { double('Organisation', id: 42) }
  let(:account) { double('Account', id: 7, organisation: organisation) }
  let(:catalog_item) { instance_double(Catalog::Item, id: 101, display_id: 21, workspace_id: 2, account: account) }

  describe '#transform_checklist_template_mappings_export' do
    let(:transformer) { described_class.new }

    before do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
    end

    it 'embeds export rows with checklist_template_api_name' do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).with(
        hash_including(include: IM::CHECKLIST_TEMPLATE_MAPPINGS_INCLUDE_TEMPLATE)
      ).and_return(
        'checklist_template_mappings' => [
          {
            'mapping_type' => 'dynamic',
            'position' => 1,
            'conditions' => { 'all' => [] },
            'checklist_template' => { 'api_name' => 'onboarding_template' }
          }
        ]
      )

      hash = {}
      transformer.send(:transform_checklist_template_mappings_export, hash, catalog_item)
      expect(hash[:checklist_template_mappings]).to eq(
        [
          {
            checklist_template_api_name: 'onboarding_template',
            mapping_type: 'dynamic',
            checklistable_type: 'catalog_item',
            position: 1,
            conditions: { 'all' => [] }
          }
        ]
      )
    end
  end

  describe '#apply_config_dependency_transforms!' do
    let(:transformer) { described_class.new }

    it 'runs transform_config and checklist template dependency transform' do
      expect(transformer).to receive(:transform_config).with({}, catalog_item).ordered
      expect(transformer).to receive(:transform_checklist_template_dependencies_from_mappings).with(catalog_item).ordered
      transformer.apply_config_dependency_transforms!(catalog_item)
    end
  end

  describe '#export_conditions_for_embedded_dump' do
    let(:transformer) { described_class.new }

    before do
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'hr'))
      allow(Itil::Department).to receive(:find_by).with(id: 5).and_return(instance_double('Itil::Department', api_name: 'payroll_dept'))
    end

    it 'rewrites requester lookup rules: leaves name unchanged and turns numeric value into im_ref' do
      cond = {
        'all' => [
          { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is', 'value' => 5 }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      expect(out['all'][0]['name']).to eq('department')
      expect(out['all'][0]['value']).to eq(
        'im_ref' => {
          'module_type' => 'DepartmentConfiguration',
          'api_name' => 'payroll_dept',
          'workspace_api_name' => 'hr'
        }
      )
    end

    it 'does not recurse into nested boolean groups (task-service mapping conditions are flat only)' do
      cond = {
        'all' => [
          {
            'any' => [
              { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is', 'value' => 5 }
            ]
          }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      inner = out['all'][0]['any'][0]
      expect(inner['name']).to eq('department')
      expect(inner['value']).to eq(5)
    end

    it 'does not rewrite is_empty operator values' do
      cond = {
        'all' => [
          { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is_empty', 'value' => nil }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      expect(out['all'][0]['name']).to eq('department')
      expect(out['all'][0]['value']).to be_nil
    end

    it 'rewrites requested_for reporting_manager numeric value to UserConfiguration im_ref' do
      allow(User).to receive(:find_by).with(id: 2959).and_return(instance_double('User', api_name: 'user_andrea'))

      cond = {
        'all' => [
          {
            'evaluate_on' => 'requested_for',
            'name' => 'reporting_manager',
            'operator' => 'is',
            'value' => 2959,
            'field_type' => 'object_id'
          }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      expect(out['all'][0]['value']).to eq(
        'im_ref' => {
          'module_type' => 'UserConfiguration',
          'api_name' => 'user_andrea',
          'workspace_api_name' => 'hr'
        }
      )
    end
  end

  describe '#export_conditions_for_embedded_dump — NOT_TRANSFORMED_MARK passthrough' do
    let(:transformer) { described_class.new }

    before do
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'hr'))
    end

    it 'marks the raw value when a department reference is missing on source' do
      allow(Itil::Department).to receive(:find_by).with(id: 999).and_return(nil)

      cond = {
        'all' => [
          { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is', 'value' => 999 }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      expect(out['all'][0]['value']).to eq(::InstanceManagement::Utils.apply_not_transformed_mark(999))
    end

    it 'marks a missing location_id reference' do
      allow(Cmdb::Location).to receive(:find_by).with(id: 7).and_return(nil)

      cond = {
        'all' => [
          { 'evaluate_on' => 'requester', 'name' => 'location_id', 'operator' => 'is', 'value' => 7 }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      expect(out['all'][0]['value']).to eq(::InstanceManagement::Utils.apply_not_transformed_mark(7))
    end

    it 'marks a missing reporting_manager (User) reference' do
      allow(User).to receive(:find_by).with(id: 12).and_return(nil)

      cond = {
        'all' => [
          { 'evaluate_on' => 'requested_for', 'name' => 'reporting_manager', 'operator' => 'is', 'value' => 12 }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      expect(out['all'][0]['value']).to eq(::InstanceManagement::Utils.apply_not_transformed_mark(12))
    end

    it 'marks each unresolved id in an array value (multi-select)' do
      allow(Itil::Department).to receive(:find_by).with(id: 100).and_return(nil)
      allow(Itil::Department).to receive(:find_by).with(id: 200).and_return(instance_double('Itil::Department', api_name: 'dept_b'))

      cond = {
        'all' => [
          { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'in', 'value' => [100, 200] }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      values = out['all'][0]['value']
      expect(values[0]).to eq(::InstanceManagement::Utils.apply_not_transformed_mark(100))
      expect(values[1]).to eq('im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'dept_b', 'workspace_api_name' => 'hr' })
    end

    it 'marks the rule name when the cf_* ContactField is missing on source' do
      contact_fields_relation = double('all_contact_fields')
      allow(contact_fields_relation).to receive(:index_by).and_return({})
      allow(Account.current).to receive(:all_contact_fields).and_return(contact_fields_relation)

      cond = {
        'all' => [
          { 'evaluate_on' => 'requester', 'name' => 'cf_gone', 'operator' => 'is', 'value' => 'something' }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      expect(out['all'][0]['name']).to eq(::InstanceManagement::Utils.apply_not_transformed_mark('cf_gone'))
      expect(out['all'][0]['value']).to eq('something')
    end
  end

  describe '.im_lookup_key_and_module_for_requester_rule' do
    it 'returns lookup key and IM module when rule name is a LOOKUP_FIELD_TO_IM_MODULE key' do
      expect(described_class.im_lookup_key_and_module_for_requester_rule('department')).to eq(
        %w[department DepartmentConfiguration]
      )
    end

    it 'returns [nil, nil] when rule name is not a lookup key' do
      expect(described_class.im_lookup_key_and_module_for_requester_rule('cf_department')).to eq([nil, nil])
    end
  end

  describe '#transform_checklist_template_mappings_export edge cases' do
    let(:transformer) { described_class.new }

    it 'skips when esm_agent_checklist? is false' do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(false)
      hash = {}
      transformer.send(:transform_checklist_template_mappings_export, hash, catalog_item)
      expect(hash).not_to have_key(:checklist_template_mappings)
    end

    it 'skips when fetch returns nil (rescue path)' do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_raise(StandardError)
      hash = {}
      transformer.send(:transform_checklist_template_mappings_export, hash, catalog_item)
      expect(hash).not_to have_key(:checklist_template_mappings)
    end

    it 'returns empty array when payload has no mappings' do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(
        'checklist_template_mappings' => []
      )
      hash = {}
      transformer.send(:transform_checklist_template_mappings_export, hash, catalog_item)
      expect(hash[:checklist_template_mappings]).to eq([])
    end
  end

  describe '#embedded_checklist_mapping_export_row edge cases' do
    let(:transformer) { described_class.new }

    it 'returns nil when template api_name is blank' do
      row = { 'checklist_template' => { 'name' => 'Test' }, 'mapping_type' => 'static' }
      expect(transformer.send(:embedded_checklist_mapping_export_row, row)).to be_nil
    end

    it 'returns nil when checklist_template is nil' do
      row = { 'mapping_type' => 'static' }
      expect(transformer.send(:embedded_checklist_mapping_export_row, row)).to be_nil
    end

    it 'returns nil for non-hash input' do
      expect(transformer.send(:embedded_checklist_mapping_export_row, 'bad')).to be_nil
    end

    it 'includes row api_name when present' do
      row = {
        'checklist_template' => { 'api_name' => 'tpl' },
        'mapping_type' => 'static',
        'api_name' => 'mapping_api'
      }
      result = transformer.send(:embedded_checklist_mapping_export_row, row)
      expect(result[:api_name]).to eq('mapping_api')
    end
  end

  describe '#export_conditions_for_embedded_dump — location_id path' do
    let(:transformer) { described_class.new }

    before do
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'it'))
      allow(Cmdb::Location).to receive(:find_by).with(id: 10).and_return(instance_double('Cmdb::Location', api_name: 'hq_office'))
    end

    it 'rewrites location_id to LocationConfiguration im_ref' do
      cond = {
        'all' => [
          { 'evaluate_on' => 'requester', 'name' => 'location_id', 'operator' => 'is', 'value' => 10 }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      expect(out['all'][0]['value']).to eq(
        'im_ref' => {
          'module_type' => 'LocationConfiguration',
          'api_name' => 'hq_office',
          'workspace_api_name' => 'it'
        }
      )
    end
  end

  describe '#export_conditions_for_embedded_dump — array values' do
    let(:transformer) { described_class.new }

    before do
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'hr'))
      allow(Itil::Department).to receive(:find_by).with(id: 1).and_return(instance_double('Itil::Department', api_name: 'dept_a'))
      allow(Itil::Department).to receive(:find_by).with(id: 2).and_return(instance_double('Itil::Department', api_name: 'dept_b'))
    end

    it 'rewrites each element in an array value' do
      cond = {
        'all' => [
          { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'includes_any', 'value' => [1, 2] }
        ]
      }
      out = transformer.send(:export_conditions_for_embedded_dump, cond)
      values = out['all'][0]['value']
      expect(values).to be_an(Array)
      expect(values.size).to eq(2)
      expect(values[0]).to eq('im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'dept_a', 'workspace_api_name' => 'hr' })
      expect(values[1]).to eq('im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'dept_b', 'workspace_api_name' => 'hr' })
    end
  end

  describe '#rewrite_rule_for_export! — initial_selected_option deletion' do
    let(:transformer) { described_class.new }

    before do
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'hr'))
      allow(Itil::Department).to receive(:find_by).with(id: 5).and_return(instance_double('Itil::Department', api_name: 'dept'))
    end

    it 'strips initial_selected_option from the rule' do
      rule = {
        'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is', 'value' => 5,
        'initial_selected_option' => [{ 'id' => 5, 'label' => 'Payroll' }]
      }
      transformer.send(:rewrite_rule_for_export!, rule)
      expect(rule).not_to have_key('initial_selected_option')
    end
  end

  describe '.im_lookup_key_and_module_for_requester_rule — location_id' do
    it 'returns LocationConfiguration for location_id' do
      expect(described_class.im_lookup_key_and_module_for_requester_rule('location_id')).to eq(
        %w[location_id LocationConfiguration]
      )
    end

    it 'returns UserConfiguration for reporting_manager' do
      expect(described_class.im_lookup_key_and_module_for_requester_rule('reporting_manager')).to eq(
        %w[reporting_manager UserConfiguration]
      )
    end
  end

  describe '.im_lookup_key_and_module_for_requester_rule — strip / edge' do
    it 'strips whitespace from lookup_key' do
      expect(described_class.im_lookup_key_and_module_for_requester_rule(' department ')).to eq(%w[department DepartmentConfiguration])
    end

    it 'converts non-string to string' do
      expect(described_class.im_lookup_key_and_module_for_requester_rule(:department)).to eq(%w[department DepartmentConfiguration])
    end
  end

  describe '#transform_checklist_template_mappings_export — blank payload' do
    let(:transformer) { described_class.new }

    before do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
    end

    it 'assigns an empty array when fetch returns an empty hash' do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return({})
      hash = {}
      transformer.send(:transform_checklist_template_mappings_export, hash, catalog_item)
      expect(hash[:checklist_template_mappings]).to eq([])
    end
  end

  describe '#transform_checklist_template_mappings_export — multiple rows with conditions' do
    let(:transformer) { described_class.new }

    before do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'hr'))
      allow(Itil::Department).to receive(:find_by).with(id: 5).and_return(instance_double('Itil::Department', api_name: 'payroll'))
    end

    it 'exports multiple rows and resolves conditions with im_ref' do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(
        'checklist_template_mappings' => [
          {
            'mapping_type' => 'dynamic',
            'position' => 1,
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is', 'value' => 5,
                  'initial_selected_option' => [{ 'id' => 5, 'label' => 'Payroll' }] }
              ]
            },
            'checklist_template' => { 'api_name' => 'tpl_a' },
            'api_name' => 'mapping_one'
          },
          {
            'mapping_type' => 'static',
            'checklist_template' => { 'api_name' => 'tpl_b' }
          }
        ]
      )

      hash = {}
      transformer.send(:transform_checklist_template_mappings_export, hash, catalog_item)
      rows = hash[:checklist_template_mappings]
      expect(rows.size).to eq(2)

      first = rows[0]
      expect(first[:checklist_template_api_name]).to eq('tpl_a')
      expect(first[:api_name]).to eq('mapping_one')
      expect(first[:position]).to eq(1)
      cond_val = first[:conditions]['all'][0]['value']
      expect(cond_val).to eq('im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'payroll', 'workspace_api_name' => 'hr' })
      expect(first[:conditions]['all'][0]).not_to have_key('initial_selected_option')

      second = rows[1]
      expect(second[:checklist_template_api_name]).to eq('tpl_b')
      expect(second).not_to have_key(:position)
      expect(second).not_to have_key(:conditions)
    end
  end

  describe '#fetch_checklist_mappings' do
    let(:transformer) { described_class.new }

    it 'passes workspace_id, checklistable_type, checklistable_id (= catalog_item.id), and include' do
      expect(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).with(
        workspace_id: 2,
        checklistable_type: 'catalog_item',
        checklistable_id: 101,
        include: 'checklist_template'
      ).and_return('checklist_template_mappings' => [])

      transformer.send(:fetch_checklist_mappings, catalog_item, include: 'checklist_template')
    end

    it 'returns nil on ChecklistMappingsError' do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings)
        .and_raise(TaskManagement::Service::ChecklistMappingsError.new('fail'))
      result = transformer.send(:fetch_checklist_mappings, catalog_item)
      expect(result).to be_nil
    end
  end

  describe '#walk_condition_rules — any key' do
    let(:transformer) { described_class.new }

    it 'yields rules under the any key when all is absent' do
      cond = { 'any' => [{ 'name' => 'department' }] }
      yielded = []
      transformer.send(:walk_condition_rules, cond) { |r| yielded << r }
      expect(yielded).to eq([{ 'name' => 'department' }])
    end

    it 'returns nil for non-hash input' do
      yielded = []
      transformer.send(:walk_condition_rules, 'bad') { |r| yielded << r }
      expect(yielded).to be_empty
    end

    it 'returns nil when neither all nor any is an array' do
      yielded = []
      transformer.send(:walk_condition_rules, { 'all' => 'bad', 'any' => 'bad' }) { |r| yielded << r }
      expect(yielded).to be_empty
    end

    it 'skips nested group nodes and only yields leaf rules' do
      cond = {
        'all' => [
          { 'name' => 'leaf_rule', 'operator' => 'is', 'value' => 1 },
          { 'any' => [{ 'name' => 'nested' }] }
        ]
      }
      yielded = []
      transformer.send(:walk_condition_rules, cond) { |r| yielded << r }
      expect(yielded.map { |r| r['name'] }).to eq(['leaf_rule'])
    end

    it 'skips non-hash array entries' do
      cond = { 'all' => ['not_a_hash', 42, { 'name' => 'leaf_rule' }] }
      yielded = []
      transformer.send(:walk_condition_rules, cond) { |r| yielded << r }
      expect(yielded.map { |r| r['name'] }).to eq(['leaf_rule'])
    end
  end

  describe '#rewrite_rule_for_export! — branch paths' do
    let(:transformer) { described_class.new }

    before do
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'hr'))
    end

    it 'returns nil for non-hash input' do
      expect(transformer.send(:rewrite_rule_for_export!, nil)).to be_nil
    end

    it 'returns early when evaluate_on is not requester or requested_for' do
      rule = { 'evaluate_on' => 'agent', 'name' => 'department', 'operator' => 'is', 'value' => 5 }
      transformer.send(:rewrite_rule_for_export!, rule)
      expect(rule['value']).to eq(5)
    end

    it 'returns early when operator is is_not_empty' do
      rule = { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is_not_empty', 'value' => nil }
      transformer.send(:rewrite_rule_for_export!, rule)
      expect(rule['value']).to be_nil
    end

    it 'returns early when field name is not a lookup field' do
      rule = { 'evaluate_on' => 'requester', 'name' => 'custom_field', 'operator' => 'is', 'value' => 42 }
      transformer.send(:rewrite_rule_for_export!, rule)
      expect(rule['value']).to eq(42)
    end
  end

  describe '#rewrite_rule_for_export! — custom user field (cf_*) path' do
    let(:transformer) { described_class.new }
    let(:contact_fields_relation) { double('all_contact_fields') }
    let(:contact_field) do
      field = instance_double('ContactField', name: 'cf_date03')
      allow(field).to receive(:safe_send).with(:entity_api_name).and_return('test_date')
      field
    end

    before do
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'hr'))
      allow(Account.current).to receive(:all_contact_fields).and_return(contact_fields_relation)
    end

    it 'swaps the cf_* slot name with the ContactField entity_api_name' do
      allow(contact_fields_relation).to receive(:index_by).and_return('cf_date03' => contact_field)

      rule = {
        'evaluate_on' => 'requester', 'name' => 'cf_date03', 'operator' => 'is',
        'value' => '2026-04-24', 'field_type' => 'date'
      }
      transformer.send(:rewrite_rule_for_export!, rule)
      expect(rule['name']).to eq('test_date')
      expect(rule['value']).to eq('2026-04-24')
    end

    it 'marks the rule name with NOT_TRANSFORMED_MARK when the cf_* ContactField is missing locally' do
      allow(contact_fields_relation).to receive(:index_by).and_return({})

      rule = { 'evaluate_on' => 'requester', 'name' => 'cf_missing', 'operator' => 'is', 'value' => 'v' }
      transformer.send(:rewrite_rule_for_export!, rule)
      expect(rule['name']).to eq(::InstanceManagement::Utils.apply_not_transformed_mark('cf_missing'))
      expect(rule['value']).to eq('v')
    end

    it 'marks the rule name with NOT_TRANSFORMED_MARK when the ContactField has a blank entity_api_name' do
      blank_field = instance_double('ContactField', name: 'cf_blank')
      allow(blank_field).to receive(:safe_send).with(:entity_api_name).and_return(nil)
      allow(contact_fields_relation).to receive(:index_by).and_return('cf_blank' => blank_field)

      rule = { 'evaluate_on' => 'requester', 'name' => 'cf_blank', 'operator' => 'is', 'value' => 'v' }
      transformer.send(:rewrite_rule_for_export!, rule)
      expect(rule['name']).to eq(::InstanceManagement::Utils.apply_not_transformed_mark('cf_blank'))
    end

    it 'memoises the contact-field lookup across rules in the same transformer' do
      expect(contact_fields_relation).to receive(:index_by).once.and_return('cf_date03' => contact_field)

      2.times do
        transformer.send(:rewrite_rule_for_export!, {
          'evaluate_on' => 'requested_for', 'name' => 'cf_date03', 'operator' => 'is', 'value' => 'v'
        })
      end
    end
  end

  describe '#single_lookup_to_im_ref — branch paths' do
    let(:transformer) { described_class.new }

    it 'returns hash value unchanged' do
      v = { 'im_ref' => { 'api_name' => 'x' } }
      expect(transformer.send(:single_lookup_to_im_ref, v, 'department', 'DepartmentConfiguration', 'hr')).to eq(v)
    end

    it 'returns non-integer-like string unchanged' do
      expect(transformer.send(:single_lookup_to_im_ref, 'abc', 'department', 'DepartmentConfiguration', 'hr')).to eq('abc')
    end

    it 'marks the raw value with NOT_TRANSFORMED_MARK when api_name_for_lookup_field returns nil' do
      allow(Itil::Department).to receive(:find_by).and_return(nil)
      expect(transformer.send(:single_lookup_to_im_ref, 999, 'department', 'DepartmentConfiguration', 'hr'))
        .to eq(::InstanceManagement::Utils.apply_not_transformed_mark(999))
    end

    it 'marks string-integer ids when api_name_for_lookup_field returns nil' do
      allow(Itil::Department).to receive(:find_by).and_return(nil)
      expect(transformer.send(:single_lookup_to_im_ref, '42', 'department', 'DepartmentConfiguration', 'hr'))
        .to eq(::InstanceManagement::Utils.apply_not_transformed_mark('42'))
    end

    it 'converts string integer id' do
      allow(Itil::Department).to receive(:find_by).with(id: 5).and_return(instance_double('Itil::Department', api_name: 'dept'))
      result = transformer.send(:single_lookup_to_im_ref, '5', 'department', 'DepartmentConfiguration', 'hr')
      expect(result).to eq('im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'dept', 'workspace_api_name' => 'hr' })
    end
  end

  describe '#api_name_for_lookup_field — all field types' do
    let(:transformer) { described_class.new }

    it 'returns nil for department when not found' do
      allow(Itil::Department).to receive(:find_by).with(id: 1).and_return(nil)
      expect(transformer.send(:api_name_for_lookup_field, 'department', 1)).to be_nil
    end

    it 'returns api_name for location_id' do
      allow(Cmdb::Location).to receive(:find_by).with(id: 2).and_return(instance_double('Cmdb::Location', api_name: 'loc'))
      expect(transformer.send(:api_name_for_lookup_field, 'location_id', 2)).to eq('loc')
    end

    it 'returns nil for location_id when not found' do
      allow(Cmdb::Location).to receive(:find_by).with(id: 2).and_return(nil)
      expect(transformer.send(:api_name_for_lookup_field, 'location_id', 2)).to be_nil
    end

    it 'returns api_name for reporting_manager' do
      allow(User).to receive(:find_by).with(id: 3).and_return(instance_double('User', api_name: 'user_a'))
      expect(transformer.send(:api_name_for_lookup_field, 'reporting_manager', 3)).to eq('user_a')
    end

    it 'returns nil for reporting_manager when not found' do
      allow(User).to receive(:find_by).with(id: 3).and_return(nil)
      expect(transformer.send(:api_name_for_lookup_field, 'reporting_manager', 3)).to be_nil
    end

    it 'returns nil for unknown field_name' do
      expect(transformer.send(:api_name_for_lookup_field, 'unknown', 1)).to be_nil
    end
  end

  describe '#integer_like_id?' do
    let(:transformer) { described_class.new }

    it 'returns true for integer' do
      expect(transformer.send(:integer_like_id?, 42)).to be true
    end

    it 'returns true for numeric string' do
      expect(transformer.send(:integer_like_id?, '42')).to be true
    end

    it 'returns false for non-numeric string' do
      expect(transformer.send(:integer_like_id?, 'abc')).to be false
    end

    it 'returns false for nil' do
      expect(transformer.send(:integer_like_id?, nil)).to be false
    end
  end

  describe '#lookup_record_for_field' do
    let(:transformer) { described_class.new }

    it 'returns the Itil::Department record for the department lookup' do
      dept = instance_double('Itil::Department')
      allow(Itil::Department).to receive(:find_by).with(id: 5).and_return(dept)
      expect(transformer.send(:lookup_record_for_field, 'department', 5)).to eq(dept)
    end

    it 'returns the Cmdb::Location record for the location_id lookup' do
      loc = instance_double('Cmdb::Location')
      allow(Cmdb::Location).to receive(:find_by).with(id: 9).and_return(loc)
      expect(transformer.send(:lookup_record_for_field, 'location_id', 9)).to eq(loc)
    end

    it 'returns the User record for the reporting_manager lookup' do
      user = instance_double('User')
      allow(User).to receive(:find_by).with(id: 11).and_return(user)
      expect(transformer.send(:lookup_record_for_field, 'reporting_manager', 11)).to eq(user)
    end

    it 'returns nil for an unknown field name (no when matches)' do
      expect(transformer.send(:lookup_record_for_field, 'something_unknown', 1)).to be_nil
    end
  end

  describe '#export_lookup_value_as_im_refs — scalar' do
    let(:transformer) { described_class.new }

    before do
      allow(Workspace).to receive(:current).and_return(instance_double('Workspace', api_name: 'hr'))
      allow(Itil::Department).to receive(:find_by).with(id: 7).and_return(instance_double('Itil::Department', api_name: 'finance'))
    end

    it 'converts a scalar value to im_ref' do
      result = transformer.send(:export_lookup_value_as_im_refs, 7, 'department', 'DepartmentConfiguration')
      expect(result).to eq('im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'finance', 'workspace_api_name' => 'hr' })
    end
  end

  describe '#export_lookup_value_as_im_refs — nil workspace' do
    let(:transformer) { described_class.new }

    before do
      allow(Workspace).to receive(:current).and_return(nil)
      allow(Itil::Department).to receive(:find_by).with(id: 7).and_return(instance_double('Itil::Department', api_name: 'finance'))
    end

    it 'omits workspace_api_name from im_ref when Workspace.current is nil' do
      result = transformer.send(:export_lookup_value_as_im_refs, 7, 'department', 'DepartmentConfiguration')
      expect(result).to eq('im_ref' => { 'module_type' => 'DepartmentConfiguration', 'api_name' => 'finance' })
    end
  end

  describe '#transform — top-level dispatch' do
    let(:transformer) { described_class.new }

    it 'invokes every nested transform_* helper and then appends checklist template dependencies' do
      expect(transformer).to receive(:transform_config).with(instance_of(Hash), catalog_item).ordered
      expect(transformer).to receive(:transform_agent_groups).with(instance_of(Hash), catalog_item).ordered
      expect(transformer).to receive(:transform_agent_ws_visibilities).with(instance_of(Hash), catalog_item).ordered
      expect(transformer).to receive(:transform_requester_groups).with(instance_of(Hash), catalog_item).ordered
      expect(transformer).to receive(:transform_additional_items).with(instance_of(Hash), catalog_item).ordered
      expect(transformer).to receive(:transform_attached_product).with(instance_of(Hash), catalog_item).ordered
      expect(transformer).to receive(:transform_asset_type).with(instance_of(Hash), catalog_item).ordered
      expect(transformer).to receive(:transform_checklist_template_mappings_export).with(instance_of(Hash), catalog_item).ordered
      expect(transformer).to receive(:transform_checklist_template_dependencies_from_mappings).with(catalog_item).ordered

      transformer.transform({}, catalog_item)
    end
  end

  describe '#transform_config' do
    let(:transformer) { described_class.new }

    it 'returns early when object.configs is nil' do
      obj = instance_double(Catalog::Item, configs: nil)
      hash = {}
      transformer.send(:transform_config, hash, obj)
      expect(hash).to eq({})
    end

    it 'stores configs hash on result and yields each requested_for condition' do
      configs = { 'some' => 'configs' }
      obj = instance_double(Catalog::Item, configs: configs)
      expect(::InstanceManagement::Utils).to receive(:each_requested_for_condition).with(configs)
      hash = {}
      transformer.send(:transform_config, hash, obj)
      expect(hash[:configs]).to eq(configs)
    end

    it 'resolves a condition value to a dependency when the referenced model is found' do
      configs = {}
      obj = instance_double(Catalog::Item, configs: configs)
      mod = double('SomeModule')
      cond = { 'value' => 42 }
      found_model = double('Entity')

      allow(::InstanceManagement::Utils).to receive(:each_requested_for_condition)
        .with(configs).and_yield(cond, mod, :SomeModuleConfiguration)
      expect(mod).to receive(:find_by).with(id: 42).and_return(found_model)
      expect(transformer).to receive(:construct_dependency).with(found_model, 42, :SomeModuleConfiguration).and_return('resolved_api_name')

      transformer.send(:transform_config, {}, obj)
      expect(cond['value']).to eq('resolved_api_name')
    end

    it 'applies not_transformed mark when the referenced model is missing' do
      configs = {}
      obj = instance_double(Catalog::Item, configs: configs)
      mod = double('SomeModule')
      cond = { 'value' => 999 }

      allow(::InstanceManagement::Utils).to receive(:each_requested_for_condition)
        .with(configs).and_yield(cond, mod, :SomeModuleConfiguration)
      expect(mod).to receive(:find_by).with(id: 999).and_return(nil)
      expect(::InstanceManagement::Utils).to receive(:apply_not_transformed_mark).with(999).and_return({ '__nt__' => 999 })

      transformer.send(:transform_config, {}, obj)
      expect(cond['value']).to eq({ '__nt__' => 999 })
    end
  end

  describe '#transform_agent_groups' do
    let(:transformer) { described_class.new }

    it 'returns early when object has no agent_group_visibilities' do
      obj = double('obj', agent_group_visibilities: [])
      hash = {}
      transformer.send(:transform_agent_groups, hash, obj)
      expect(hash).to eq({})
    end

    it 'maps group_ids to api_names' do
      obj = double('obj', agent_group_visibilities: [double(group_id: 1), double(group_id: 2)])
      rel = double('groups_rel', collect: %w[group_a group_b])
      expect(Group).to receive(:where).with(id: [1, 2]).and_return(rel)
      hash = {}
      transformer.send(:transform_agent_groups, hash, obj)
      expect(hash[:agent_group_visibilities]).to eq(group_id: %w[group_a group_b])
    end
  end

  describe '#transform_agent_ws_visibilities' do
    let(:transformer) { described_class.new }

    it 'returns early when object has no agent_workspace_visibilities' do
      obj = double('obj', agent_workspace_visibilities: [])
      hash = {}
      transformer.send(:transform_agent_ws_visibilities, hash, obj)
      expect(hash).to eq({})
    end

    it 'maps workspace display_ids to api_names' do
      obj = double('obj', agent_workspace_visibilities: [double(group_id: 10), double(group_id: 20)])
      rel = double('ws_rel', collect: %w[ws_a ws_b])
      expect(Workspace).to receive(:where).with(display_id: [10, 20]).and_return(rel)
      hash = {}
      transformer.send(:transform_agent_ws_visibilities, hash, obj)
      expect(hash[:agent_workspace_visibilities]).to eq(group_id: %w[ws_a ws_b])
    end
  end

  describe '#transform_requester_groups' do
    let(:transformer) { described_class.new }

    it 'returns early when object has no requester_group_visibilities' do
      obj = double('obj', requester_group_visibilities: [])
      hash = {}
      transformer.send(:transform_requester_groups, hash, obj)
      expect(hash).to eq({})
    end

    it 'maps requester group_ids to api_names' do
      obj = double('obj', requester_group_visibilities: [double(group_id: 5), double(group_id: 6)])
      rel = double('rel', collect: %w[req_a req_b])
      expect(Itil::RequesterGroup).to receive(:where).with(id: [5, 6]).and_return(rel)
      hash = {}
      transformer.send(:transform_requester_groups, hash, obj)
      expect(hash[:requester_group_visibilities]).to eq(group_id: %w[req_a req_b])
    end
  end

  describe '#transform_additional_items' do
    let(:transformer) { described_class.new }

    it 'returns early when item_mappings is blank' do
      obj = double('obj')
      allow(obj).to receive_message_chain(:item_mappings, :includes).with(:item).and_return([])
      hash = {}
      transformer.send(:transform_additional_items, hash, obj)
      expect(hash).to eq({})
    end

    it 'skips mappings whose additional item is blank or whose workspace is deleted' do
      ws_deleted = double('ws', deleted?: true, api_name: 'ws_deleted')
      ws_active  = double('ws', deleted?: false, api_name: 'ws_ok')
      add_deleted = double('add', workspace: ws_deleted)
      add_active  = double('add', workspace: ws_active)

      mapping_blank = double('mapping', mandatory: true,  additional: nil,         additional_item_id: 1)
      mapping_del   = double('mapping', mandatory: false, additional: add_deleted, additional_item_id: 2)
      mapping_ok    = double('mapping', mandatory: true,  additional: add_active,  additional_item_id: 3)
      mappings = [mapping_blank, mapping_del, mapping_ok]

      obj = double('obj')
      allow(obj).to receive_message_chain(:item_mappings, :includes).with(:item).and_return(mappings)
      allow(transformer).to receive(:construct_dependency).with(add_active, 3, :CatalogItemConfiguration).and_return('item_ok')

      hash = {}
      transformer.send(:transform_additional_items, hash, obj)
      expect(hash[:item_mappings_attributes]).to eq([[true, 'item_ok', 'ws_ok']])
    end
  end

  describe '#transform_asset_type' do
    let(:transformer) { described_class.new }

    it 'returns early when ci_type_id is blank' do
      obj = double('obj', ci_type_id: nil)
      hash = {}
      transformer.send(:transform_asset_type, hash, obj)
      expect(hash).to eq({})
    end

    it 'constructs an AssetTypeConfiguration dependency from ci_type' do
      ci_type = double('CiType')
      obj = double('obj', ci_type_id: 12, ci_type: ci_type)
      expect(transformer).to receive(:construct_dependency).with(ci_type, 12, :AssetTypeConfiguration).and_return('asset_api')
      hash = {}
      transformer.send(:transform_asset_type, hash, obj)
      expect(hash[:ci_type_id]).to eq('asset_api')
    end
  end

  describe '#transform_attached_product' do
    let(:transformer) { described_class.new }

    it 'returns early when product_id is blank' do
      obj = double('obj', product_id: nil, software?: false)
      hash = {}
      transformer.send(:transform_attached_product, hash, obj)
      expect(hash).to eq({})
    end

    it 'returns early for software items (hardware-product export does not apply)' do
      obj = double('obj', product_id: 5, software?: true)
      hash = {}
      transformer.send(:transform_attached_product, hash, obj)
      expect(hash).to eq({})
    end

    it 'constructs a ProductConfiguration dependency when product_id is present' do
      product = double('Product')
      obj = double('obj', product_id: 7, software?: false, product: product)
      expect(transformer).to receive(:construct_dependency).with(product, 7, :ProductConfiguration).and_return('prod_api')
      hash = {}
      transformer.send(:transform_attached_product, hash, obj)
      expect(hash[:product_id]).to eq('prod_api')
    end
  end

  describe '#transform_checklist_template_dependencies_from_mappings' do
    let(:transformer) { described_class.new }

    before do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(true)
    end

    it 'no-ops when esm_agent_checklist? is false' do
      allow(Account.current).to receive(:esm_agent_checklist?).and_return(false)
      expect(TaskManagement::Service).not_to receive(:fetch_checklist_template_mappings)
      transformer.send(:transform_checklist_template_dependencies_from_mappings, catalog_item)
    end

    it 'no-ops when fetch returns nil (rescue path)' do
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings)
        .and_raise(TaskManagement::Service::ChecklistMappingsError.new('boom'))
      expect(transformer).not_to receive(:construct_checklist_template_remote_dependencies_from_payload)
      expect(transformer).not_to receive(:construct_mapping_rule_field_dependencies_from_payload)
      transformer.send(:transform_checklist_template_dependencies_from_mappings, catalog_item)
    end

    it 'delegates to both the template and rule-field dependency walkers when fetch succeeds' do
      payload = { 'checklist_template_mappings' => [] }
      allow(TaskManagement::Service).to receive(:fetch_checklist_template_mappings).and_return(payload)
      expect(transformer).to receive(:construct_checklist_template_remote_dependencies_from_payload).with(payload, catalog_item)
      expect(transformer).to receive(:construct_mapping_rule_field_dependencies_from_payload).with(payload)
      transformer.send(:transform_checklist_template_dependencies_from_mappings, catalog_item)
    end
  end

  describe '#construct_mapping_rule_field_dependencies_from_payload' do
    let(:transformer) { described_class.new }

    def run_with(payload)
      transformer.send(:construct_mapping_rule_field_dependencies_from_payload, payload)
    end

    it 'initialises dependency_hash[:dependencies] and does nothing for empty payloads' do
      run_with({})
      expect(transformer.dependency_hash[:dependencies]).to eq([])
    end

    it 'skips non-hash rows and rows with blank conditions' do
      payload = {
        'checklist_template_mappings' => [
          'not_a_hash',
          { 'conditions' => nil },
          { 'conditions' => '' }
        ]
      }
      expect(transformer).not_to receive(:register_mapping_rule_field_dependency)
      run_with(payload)
    end

    it 'register_mapping_rule_field_dependency returns silently for non-hash rules' do
      expect(transformer).not_to receive(:register_custom_user_field_dependency)
      expect(transformer).not_to receive(:register_lookup_field_dependency)
      transformer.send(:register_mapping_rule_field_dependency, 'not_a_hash')
      transformer.send(:register_mapping_rule_field_dependency, nil)
    end

    it 'skips rules whose name is blank after stripping' do
      payload = {
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => '   ', 'operator' => 'is', 'value' => 5 },
                { 'evaluate_on' => 'requester', 'name' => nil, 'operator' => 'is', 'value' => 5 }
              ]
            }
          }
        ]
      }
      expect(transformer).not_to receive(:construct_dependency)
      run_with(payload)
    end

    it 'ignores rules not scoped to requester/requested_for' do
      payload = {
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'assigned_to', 'name' => 'department', 'operator' => 'is', 'value' => 5 }
              ]
            }
          }
        ]
      }
      expect(transformer).not_to receive(:construct_dependency)
      run_with(payload)
    end

    it 'ignores rules whose operator is empty/not_empty (no dependency value to register)' do
      payload = {
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is_empty', 'value' => nil }
              ]
            }
          }
        ]
      }
      expect(transformer).not_to receive(:construct_dependency)
      run_with(payload)
    end

    it 'registers a UserFieldConfiguration dependency for a cf_* rule name' do
      contact_field = instance_double('ContactField', name: 'cf_test_date')
      fields_relation = double('all_contact_fields')
      allow(fields_relation).to receive(:index_by).and_return('cf_test_date' => contact_field)
      allow(Account.current).to receive(:all_contact_fields).and_return(fields_relation)

      expect(transformer).to receive(:construct_dependency)
        .with(contact_field, 'cf_test_date', :UserFieldConfiguration)

      run_with(
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => 'cf_test_date', 'operator' => 'is', 'value' => '2026-04-24' }
              ]
            }
          }
        ]
      )
    end

    it 'skips cf_* rules whose ContactField is missing locally' do
      fields_relation = double('all_contact_fields')
      allow(fields_relation).to receive(:index_by).and_return({})
      allow(Account.current).to receive(:all_contact_fields).and_return(fields_relation)

      expect(transformer).not_to receive(:construct_dependency)
      run_with(
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => 'cf_missing', 'operator' => 'is', 'value' => 'v' }
              ]
            }
          }
        ]
      )
    end

    it 'registers DepartmentConfiguration / LocationConfiguration / UserConfiguration deps for standard requester lookups' do
      dept = instance_double('Itil::Department')
      loc  = instance_double('Cmdb::Location')
      user = instance_double('User')
      allow(Itil::Department).to receive(:find_by).with(id: 5).and_return(dept)
      allow(Cmdb::Location).to receive(:find_by).with(id: 9).and_return(loc)
      allow(User).to receive(:find_by).with(id: 11).and_return(user)

      expect(transformer).to receive(:construct_dependency).with(dept, 5, :DepartmentConfiguration)
      expect(transformer).to receive(:construct_dependency).with(loc,  9, :LocationConfiguration)
      expect(transformer).to receive(:construct_dependency).with(user, 11, :UserConfiguration)

      run_with(
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester',     'name' => 'department',        'operator' => 'is', 'value' => 5 },
                { 'evaluate_on' => 'requested_for', 'name' => 'location_id',       'operator' => 'is', 'value' => 9 },
                { 'evaluate_on' => 'requester',     'name' => 'reporting_manager', 'operator' => 'is', 'value' => 11 }
              ]
            }
          }
        ]
      )
    end

    it 'registers one dependency per id when the rule value is an array (multi-select)' do
      d1 = instance_double('Itil::Department')
      d2 = instance_double('Itil::Department')
      allow(Itil::Department).to receive(:find_by).with(id: 1).and_return(d1)
      allow(Itil::Department).to receive(:find_by).with(id: 2).and_return(d2)

      expect(transformer).to receive(:construct_dependency).with(d1, 1, :DepartmentConfiguration)
      expect(transformer).to receive(:construct_dependency).with(d2, 2, :DepartmentConfiguration)

      run_with(
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'in', 'value' => [1, '2'] }
              ]
            }
          }
        ]
      )
    end

    it 'skips hash-shaped values (already-rewritten im_refs) and non-integer-like strings' do
      expect(transformer).not_to receive(:construct_dependency)

      run_with(
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is',
                  'value' => { 'im_ref' => { 'api_name' => 'x' } } },
                { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is', 'value' => 'abc' }
              ]
            }
          }
        ]
      )
    end

    it 'skips Hash entries inside an array value (already-rewritten im_refs) and registers only integer-like ids' do
      dept = instance_double('Itil::Department')
      allow(Itil::Department).to receive(:find_by).with(id: 5).and_return(dept)

      expect(transformer).to receive(:construct_dependency).with(dept, 5, :DepartmentConfiguration).once

      run_with(
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                {
                  'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'in',
                  'value' => [{ 'im_ref' => { 'api_name' => 'finance' } }, 5, 'abc']
                }
              ]
            }
          }
        ]
      )
    end

    it 'skips standard lookup rules whose record is missing (find_by nil)' do
      allow(Itil::Department).to receive(:find_by).with(id: 404).and_return(nil)
      expect(transformer).not_to receive(:construct_dependency)

      run_with(
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => 'department', 'operator' => 'is', 'value' => 404 }
              ]
            }
          }
        ]
      )
    end

    it 'ignores rule names that are neither cf_* nor known lookup fields' do
      expect(transformer).not_to receive(:construct_dependency)

      run_with(
        'checklist_template_mappings' => [
          {
            'conditions' => {
              'all' => [
                { 'evaluate_on' => 'requester', 'name' => 'priority', 'operator' => 'is', 'value' => 3 }
              ]
            }
          }
        ]
      )
    end
  end

  describe '#construct_checklist_template_remote_dependencies_from_payload' do
    let(:transformer) { described_class.new }
    let(:active_scope) { double('active_remote_modules_scope') }

    before do
      allow(InstanceServiceModuleMapping).to receive(:active_remote_modules).and_return(active_scope)
    end

    it 'initialises dependency_hash[:dependencies] but bails when the checklist template module is inactive' do
      allow(active_scope).to receive(:exists?).with(
        module_config_name: IM::CHECKLIST_TEMPLATE_MODULE_CONFIG
      ).and_return(false)
      expect(transformer).not_to receive(:construct_remote_dependency)
      transformer.send(:construct_checklist_template_remote_dependencies_from_payload, { 'checklist_template_mappings' => [{ 'checklist_template' => { 'id' => 'T1' } }] }, catalog_item)
      expect(transformer.dependency_hash[:dependencies]).to eq([])
    end

    it 'bails when catalog_item is nil' do
      allow(active_scope).to receive(:exists?).and_return(true)
      expect(transformer).not_to receive(:construct_remote_dependency)
      transformer.send(:construct_checklist_template_remote_dependencies_from_payload, {}, nil)
    end

    it 'bails when catalog_item.id is blank' do
      blank_id_item = instance_double(Catalog::Item, id: nil, display_id: 1, workspace_id: 2)
      allow(active_scope).to receive(:exists?).and_return(true)
      expect(transformer).not_to receive(:construct_remote_dependency)
      transformer.send(:construct_checklist_template_remote_dependencies_from_payload, {}, blank_id_item)
    end

    it 'bails when catalog_item.display_id is blank' do
      blank_disp_item = instance_double(Catalog::Item, id: 1, display_id: nil, workspace_id: 2)
      allow(active_scope).to receive(:exists?).and_return(true)
      expect(transformer).not_to receive(:construct_remote_dependency)
      transformer.send(:construct_checklist_template_remote_dependencies_from_payload, {}, blank_disp_item)
    end

    it 'skips rows that are not hashes and rows where template id is blank' do
      allow(active_scope).to receive(:exists?).and_return(true)
      payload = {
        'checklist_template_mappings' => [
          'not_a_hash',
          { 'checklist_template' => { 'api_name' => 'no_id' } },
          { 'checklist_template' => nil }
        ]
      }
      expect(transformer).not_to receive(:construct_remote_dependency)
      transformer.send(:construct_checklist_template_remote_dependencies_from_payload, payload, catalog_item)
    end

    it 'dedupes repeated template ids and constructs one remote dependency per unique id' do
      allow(active_scope).to receive(:exists?).and_return(true)
      payload = {
        'checklist_template_mappings' => [
          { 'checklist_template' => { 'id' => 'T-1' } },
          { 'checklist_template' => { 'id' => 'T-1' } },
          { 'checklist_template' => { 'id' => 'T-2' } }
        ]
      }
      expect(transformer).to receive(:construct_remote_dependency).with(
        'T-1', IM::CHECKLIST_TEMPLATE_MODULE_CONFIG, IM::CHECKLIST_TEMPLATE_ENTITY_TYPE,
        workspace_id: catalog_item.workspace_id
      ).once
      expect(transformer).to receive(:construct_remote_dependency).with(
        'T-2', IM::CHECKLIST_TEMPLATE_MODULE_CONFIG, IM::CHECKLIST_TEMPLATE_ENTITY_TYPE,
        workspace_id: catalog_item.workspace_id
      ).once
      transformer.send(:construct_checklist_template_remote_dependencies_from_payload, payload, catalog_item)
    end

    it 'forwards catalog_item.workspace_id as the workspace_id kwarg to construct_remote_dependency' do
      allow(active_scope).to receive(:exists?).and_return(true)
      workspace_bound_item = instance_double(Catalog::Item, id: 10, display_id: 20, workspace_id: 777)
      payload = {
        'checklist_template_mappings' => [
          { 'checklist_template' => { 'id' => 'T-ws' } }
        ]
      }
      expect(transformer).to receive(:construct_remote_dependency).with(
        'T-ws', IM::CHECKLIST_TEMPLATE_MODULE_CONFIG, IM::CHECKLIST_TEMPLATE_ENTITY_TYPE,
        workspace_id: 777
      ).once
      transformer.send(:construct_checklist_template_remote_dependencies_from_payload, payload, workspace_bound_item)
    end

    it 'handles symbol-keyed checklist_template hashes via stringify' do
      allow(active_scope).to receive(:exists?).and_return(true)
      payload = {
        'checklist_template_mappings' => [
          { 'checklist_template' => { id: 'T-sym' } }
        ]
      }
      expect(transformer).to receive(:construct_remote_dependency).with(
        'T-sym', IM::CHECKLIST_TEMPLATE_MODULE_CONFIG, IM::CHECKLIST_TEMPLATE_ENTITY_TYPE,
        workspace_id: catalog_item.workspace_id
      )
      transformer.send(:construct_checklist_template_remote_dependencies_from_payload, payload, catalog_item)
    end
  end

  describe '#normalize_mappings_list' do
    let(:transformer) { described_class.new }

    it 'returns [] for blank payload' do
      expect(transformer.send(:normalize_mappings_list, nil)).to eq([])
      expect(transformer.send(:normalize_mappings_list, {})).to eq([])
    end

    it 'stringifies symbol-keyed hashes' do
      list = [{ 'checklist_template' => { 'id' => 'x' } }]
      expect(transformer.send(:normalize_mappings_list, checklist_template_mappings: list)).to eq(list)
    end

    it 'returns array when checklist_template_mappings is already an array' do
      list = [{ 'foo' => 'bar' }]
      expect(transformer.send(:normalize_mappings_list, 'checklist_template_mappings' => list)).to eq(list)
    end

    it 'returns [] when checklist_template_mappings is not an array' do
      expect(transformer.send(:normalize_mappings_list, 'checklist_template_mappings' => 'not_an_array')).to eq([])
    end

    it 'deep-stringifies nested symbol-keyed hashes so downstream helpers can skip stringify_keys' do
      list = [{ checklist_template: { id: 'x', api_name: 'tpl' }, conditions: { all: [] } }]
      result = transformer.send(:normalize_mappings_list, checklist_template_mappings: list)
      expect(result).to eq([{ 'checklist_template' => { 'id' => 'x', 'api_name' => 'tpl' }, 'conditions' => { 'all' => [] } }])
    end
  end

  describe '#checklist_template_module_active?' do
    let(:transformer) { described_class.new }

    it 'returns true when the module mapping exists' do
      scope = double('scope')
      allow(InstanceServiceModuleMapping).to receive(:active_remote_modules).and_return(scope)
      expect(scope).to receive(:exists?).with(module_config_name: IM::CHECKLIST_TEMPLATE_MODULE_CONFIG).and_return(true)
      expect(transformer.send(:checklist_template_module_active?)).to be true
    end

    it 'returns false when the module mapping is absent' do
      scope = double('scope')
      allow(InstanceServiceModuleMapping).to receive(:active_remote_modules).and_return(scope)
      allow(scope).to receive(:exists?).and_return(false)
      expect(transformer.send(:checklist_template_module_active?)).to be false
    end
  end
end
