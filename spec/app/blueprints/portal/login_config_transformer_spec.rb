# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::LoginConfigTransformer, type: :unit do
  let(:transformer) { described_class.new }

  before_all do
    @department = @account.departments.first ||
                  @account.departments.create!(name: "TestDept_#{SecureRandom.hex(4)}")
    @agent_user = @account.users.where.not(id: nil).first
    @location = @account.cmdb_locations.first ||
                @account.cmdb_locations.create!(name: "TestLocation_#{SecureRandom.hex(4)}")
  end

  before do
    @account.make_current
  end

  describe '#transform' do
    it 'returns early when configs is nil' do
      result_hash = { configs: nil }
      transformer.transform(result_hash, nil, {})

      expect(result_hash[:configs]).to be_nil
    end

    it 'returns early when configs is not a Hash' do
      result_hash = { configs: [] }
      transformer.transform(result_hash, nil, {})

      expect(result_hash[:configs]).to eq([])
    end

    it 'enriches department_ids filter with selected_choices' do
      result_hash = {
        configs: {
          'all' => [{ 'all' => [
            { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any' }
          ] }]
        }
      }
      transformer.transform(result_hash, nil, {})

      dept_filter = result_hash[:configs]['all'][0]['all'].find { |f| (f['name'] || f[:name]) == 'department_ids' }
      expect(dept_filter['selected_choices']).to be_present
      expect(dept_filter['selected_choices'].length).to eq(1)
      expect(dept_filter['selected_choices'][0][:value]).to eq(@department.id)
      expect(dept_filter['selected_choices'][0][:name]).to eq(@department.name)
    end

    it 'enriches reporting_manager_id filter with selected_choices' do
      result_hash = {
        configs: {
          'all' => [{ 'all' => [
            { 'name' => 'reporting_manager_id', 'value' => [@agent_user.id], 'operator' => 'is' }
          ] }]
        }
      }
      transformer.transform(result_hash, nil, {})

      rm_filter = result_hash[:configs]['all'][0]['all'].find { |f| (f['name'] || f[:name]) == 'reporting_manager_id' }
      expect(rm_filter['selected_choices']).to be_present
      expect(rm_filter['selected_choices'][0][:value]).to eq(@agent_user.id)
      expect(rm_filter['selected_choices'][0][:name]).to eq(@agent_user.name)
    end

    it 'enriches location_id filter with selected_choices' do
      result_hash = {
        configs: {
          'all' => [{ 'all' => [
            { 'name' => 'location_id', 'value' => [@location.id], 'operator' => 'is' }
          ] }]
        }
      }
      transformer.transform(result_hash, nil, {})

      loc_filter = result_hash[:configs]['all'][0]['all'].find { |f| (f['name'] || f[:name]) == 'location_id' }
      expect(loc_filter['selected_choices']).to be_present
      expect(loc_filter['selected_choices'][0][:value]).to eq(@location.id)
      expect(loc_filter['selected_choices'][0][:name]).to eq(@location.name)
    end

    it 'does not add selected_choices to non-lookup fields' do
      result_hash = {
        configs: {
          'all' => [{ 'all' => [
            { 'name' => 'helpdesk_agent', 'value' => 'true', 'operator' => 'is' }
          ] }]
        }
      }
      transformer.transform(result_hash, nil, {})

      agent_filter = result_hash[:configs]['all'][0]['all'].find { |f| (f['name'] || f[:name]) == 'helpdesk_agent' }
      expect(agent_filter).to be_present
      expect(agent_filter).not_to have_key('selected_choices')
    end

    it 'traverses nested any/all conditions' do
      result_hash = {
        configs: {
          'all' => [{ 'any' => [{ 'all' => [
            { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any' }
          ] }] }]
        }
      }
      transformer.transform(result_hash, nil, {})

      dept_filter = result_hash[:configs]['all'][0]['any'][0]['all'].find { |f| (f['name'] || f[:name]) == 'department_ids' }
      expect(dept_filter['selected_choices']).to be_present
      expect(dept_filter['selected_choices'][0][:value]).to eq(@department.id)
    end

    it 'does not recurse when all or any branch value is not an array' do
      result_hash = {
        configs: {
          'all' => [{
            'all' => [
              { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any' }
            ],
            'any' => 'not_an_array'
          }],
          'any' => nil
        }
      }
      transformer.transform(result_hash, nil, {})

      dept_filter = result_hash[:configs]['all'][0]['all'].find { |f| (f['name'] || f[:name]) == 'department_ids' }
      expect(dept_filter['selected_choices']).to be_present
      expect(result_hash[:configs]['all'][0]['any']).to eq('not_an_array')
      expect(result_hash[:configs]['any']).to be_nil
    end

    it 'handles symbol keys for name and value' do
      result_hash = {
        configs: {
          'all' => [{ 'all' => [
            { name: 'department_ids', value: [@department.id], operator: 'includes_any' }
          ] }]
        }
      }
      transformer.transform(result_hash, nil, {})

      dept_filter = result_hash[:configs]['all'][0]['all'].find { |f| (f['name'] || f[:name]) == 'department_ids' }
      expect(dept_filter['selected_choices']).to be_present
      expect(dept_filter['selected_choices'][0][:value]).to eq(@department.id)
    end

    it 'does not mutate the original configs hash' do
      original_configs = {
        'all' => [{ 'all' => [
          { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any' }
        ] }]
      }
      result_hash = { configs: original_configs }

      transformer.transform(result_hash, nil, {})

      dept_filter = original_configs['all'][0]['all'].find { |f| (f['name'] || f[:name]) == 'department_ids' }
      expect(dept_filter).not_to have_key('selected_choices')
    end

    it 'returns empty selected_choices for non-existent IDs' do
      result_hash = {
        configs: {
          'all' => [{ 'all' => [
            { 'name' => 'department_ids', 'value' => [999_999_999], 'operator' => 'includes_any' }
          ] }]
        }
      }
      transformer.transform(result_hash, nil, {})

      dept_filter = result_hash[:configs]['all'][0]['all'].find { |f| (f['name'] || f[:name]) == 'department_ids' }
      expect(dept_filter['selected_choices']).to eq([])
    end

    it 'skips non-hash children under all/any arrays while traversing' do
      result_hash = {
        configs: {
          'all' => [
            nil,
            { 'all' => [
              { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any' }
            ] }
          ]
        }
      }
      transformer.transform(result_hash, nil, {})

      dept_filter = result_hash[:configs]['all'][1]['all'].find { |f| (f['name'] || f[:name]) == 'department_ids' }
      expect(dept_filter['selected_choices']).to be_present
    end

    it 'enriches filters nested under a top-level any branch' do
      result_hash = {
        configs: {
          'any' => [
            { 'name' => 'location_id', 'value' => [@location.id], 'operator' => 'is' }
          ]
        }
      }
      transformer.transform(result_hash, nil, {})

      loc_filter = result_hash[:configs]['any'].find { |f| (f['name'] || f[:name]) == 'location_id' }
      expect(loc_filter['selected_choices']).to be_present
      expect(loc_filter['selected_choices'][0][:value]).to eq(@location.id)
      expect(loc_filter['selected_choices'][0][:name]).to eq(@location.name)
    end

    it 'traverses when all and any are empty arrays (each runs zero times)' do
      result_hash = { configs: { 'all' => [], 'any' => [] } }
      expect { transformer.transform(result_hash, nil, {}) }.not_to raise_error
    end

    it 'skips line 24 body when root has only all (any key missing)' do
      result_hash = { configs: { 'all' => [] } }
      transformer.transform(result_hash, nil, {})
      expect(result_hash[:configs].keys).to eq(['all'])
    end

    it 'skips line 24 body when any value is a Hash not an Array' do
      result_hash = { configs: { 'all' => [], 'any' => { 'nested' => 1 } } }
      transformer.transform(result_hash, nil, {})
      expect(result_hash[:configs]['any']).to eq('nested' => 1)
    end
  end

  describe 'traverse_config line 24 (safe-navigation branch)' do
    # #transform always does configs.deep_dup first, which replaces the root with a plain Hash
    # of fixed key => value pairs. That cannot produce [] on the guard read and nil on the
    # &.each read for the same key. This example calls traverse_config directly.
    let(:alternating_read_hash) do
      Class.new(Hash) do
        def [](key)
          @read_counts ||= Hash.new(0)
          @read_counts[key] += 1
          @read_counts[key].odd? ? [] : nil
        end
      end
    end

    it 'evaluates &.each nil short-circuit (second node[key] read is nil)' do
      node = alternating_read_hash.new
      expect { transformer.send(:traverse_config, node) { next } }.not_to raise_error
    end
  end

  describe '#resolve' do
    it 'returns an empty array for unknown lookup field names' do
      expect(transformer.send(:resolve, 'unknown_field', [1])).to eq([])
    end
  end
end
