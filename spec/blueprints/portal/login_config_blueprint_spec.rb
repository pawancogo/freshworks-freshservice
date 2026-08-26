# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Portal::LoginConfigBlueprint, type: :unit do
  before_all do
    @portal = @account.main_portal
    @department = @account.departments.first ||
    @account.departments.create!(name: "TestDept_#{SecureRandom.hex(4)}")
    @department2 = @account.departments.create!(name: "Finance_#{SecureRandom.hex(4)}")
    @agent_user = @account.users.where.not(id: nil).first
    @location = @account.cmdb_locations.first ||
    @account.cmdb_locations.create!(name: "TestLocation_#{SecureRandom.hex(4)}")
  end

  after(:all) do
    @department2&.destroy
  end

  def build_login_config(login_configs_hash, login_type: :specific)
    Portal::LoginConfig.new(
      account_id: @account.id,
      portal_id: @portal.id,
      login_type: login_type,
      login_configs: login_configs_hash
    )
  end

  def render_private_api(login_config)
    Portal::LoginConfigBlueprint.render_as_json(login_config, view: :private_api)
  end

  def find_filter(result, *keys, field_name)
    node = result['configs']
    keys.each { |k| node = node[k] }
    node.find { |f| f['name'] == field_name }
  end

  describe 'view :private_api' do
    context 'with lookup field conditions' do
      it 'enriches department filter with selected_choices' do
        login_config = build_login_config({
          'all' => [{ 'all' => [
            { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any', 'evaluate_on' => 'user' }
          ] }]
        })

        result = render_private_api(login_config)
        dept_filter = find_filter(result, 'all', 0, 'all', 'department_ids')

        expect(dept_filter['selected_choices']).to be_present
        expect(dept_filter['selected_choices'].length).to eq(1)
        expect(dept_filter['selected_choices'][0]['value']).to eq(@department.id)
        expect(dept_filter['selected_choices'][0]['name']).to eq(@department.name)
      end

      it 'enriches multiple department IDs' do
        login_config = build_login_config({
          'all' => [{ 'all' => [
            { 'name' => 'department_ids', 'value' => [@department.id, @department2.id], 'operator' => 'includes_any', 'evaluate_on' => 'user' }
          ] }]
        })

        result = render_private_api(login_config)
        dept_filter = find_filter(result, 'all', 0, 'all', 'department_ids')

        expect(dept_filter['selected_choices'].length).to eq(2)
        ids = dept_filter['selected_choices'].map { |c| c['value'] }
        expect(ids).to contain_exactly(@department.id, @department2.id)
      end

      it 'enriches reporting_manager filter with selected_choices' do
        login_config = build_login_config({
          'all' => [{ 'all' => [
            { 'name' => 'reporting_manager_id', 'value' => [@agent_user.id], 'operator' => 'is', 'evaluate_on' => 'user' }
          ] }]
        })

        result = render_private_api(login_config)
        rm_filter = find_filter(result, 'all', 0, 'all', 'reporting_manager_id')

        expect(rm_filter['selected_choices']).to be_present
        expect(rm_filter['selected_choices'][0]['value']).to eq(@agent_user.id)
        expect(rm_filter['selected_choices'][0]['name']).to eq(@agent_user.name)
      end

      it 'enriches location_id filter with selected_choices' do
        login_config = build_login_config({
          'all' => [{ 'all' => [
            { 'name' => 'location_id', 'value' => [@location.id], 'operator' => 'is', 'evaluate_on' => 'user' }
          ] }]
        })

        result = render_private_api(login_config)
        loc_filter = find_filter(result, 'all', 0, 'all', 'location_id')

        expect(loc_filter['selected_choices']).to be_present
        expect(loc_filter['selected_choices'][0]['value']).to eq(@location.id)
        expect(loc_filter['selected_choices'][0]['name']).to eq(@location.name)
      end
    end

    context 'with non-lookup field conditions' do
      it 'does not add selected_choices to non-lookup fields' do
        login_config = build_login_config({
          'all' => [{ 'all' => [
            { 'name' => 'helpdesk_agent', 'value' => 'true', 'operator' => 'is', 'evaluate_on' => 'user' }
          ] }]
        })

        result = render_private_api(login_config)
        agent_filter = find_filter(result, 'all', 0, 'all', 'helpdesk_agent')

        expect(agent_filter).to be_present
        expect(agent_filter).not_to have_key('selected_choices')
      end
    end

    context 'with mixed lookup and non-lookup fields' do
      it 'only enriches lookup fields and preserves non-lookup fields' do
        login_config = build_login_config({
          'all' => [{ 'all' => [
            { 'name' => 'helpdesk_agent', 'value' => 'true', 'operator' => 'is', 'evaluate_on' => 'user' },
            { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any', 'evaluate_on' => 'user' }
          ] }]
        })

        result = render_private_api(login_config)
        filters = result['configs']['all'][0]['all']
        agent_filter = filters.find { |f| f['name'] == 'helpdesk_agent' }
        dept_filter = filters.find { |f| f['name'] == 'department_ids' }

        expect(agent_filter).not_to have_key('selected_choices')
        expect(agent_filter['value']).to eq('true')
        expect(agent_filter['operator']).to eq('is')

        expect(dept_filter['selected_choices']).to be_present
        expect(dept_filter['value']).to eq([@department.id])
        expect(dept_filter['operator']).to eq('includes_any')
      end
    end

    context 'with nested any/all conditions' do
      it 'traverses deeply nested conditions' do
        login_config = build_login_config({
          'all' => [{ 'any' => [{ 'all' => [
            { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any', 'evaluate_on' => 'user' }
          ] }] }]
        })

        result = render_private_api(login_config)
        dept_filter = result['configs']['all'][0]['any'][0]['all'].find { |f| f['name'] == 'department_ids' }

        expect(dept_filter['selected_choices']).to be_present
        expect(dept_filter['selected_choices'][0]['value']).to eq(@department.id)
      end
    end

    context 'with nil or empty configs' do
      it 'handles nil login_configs gracefully' do
        login_config = build_login_config(nil)
        result = render_private_api(login_config)
        expect(result['configs']).to be_nil
      end

      it 'handles empty hash login_configs' do
        login_config = build_login_config({})
        result = render_private_api(login_config)
        expect(result['configs']).to eq({})
      end
    end

    context 'with non-existent IDs' do
      it 'returns empty selected_choices for deleted/missing departments' do
        login_config = build_login_config({
          'all' => [{ 'all' => [
            { 'name' => 'department_ids', 'value' => [999_999_999], 'operator' => 'includes_any', 'evaluate_on' => 'user' }
          ] }]
        })

        result = render_private_api(login_config)
        dept_filter = find_filter(result, 'all', 0, 'all', 'department_ids')
        expect(dept_filter['selected_choices']).to eq([])
      end
    end

    it 'returns type and configs keys' do
      login_config = build_login_config({ 'all' => [] }, login_type: :specific)
      result = render_private_api(login_config)

      expect(result).to have_key('type')
      expect(result).to have_key('configs')
      expect(result['type']).to eq('specific')
    end

    it 'does not mutate the original login_configs attribute' do
      original_configs = {
        'all' => [{ 'all' => [
          { 'name' => 'department_ids', 'value' => [@department.id], 'operator' => 'includes_any', 'evaluate_on' => 'user' }
        ] }]
      }
      login_config = build_login_config(original_configs)

      render_private_api(login_config)

      dept_filter = login_config.login_configs['all'][0]['all'].find { |f| f['name'] == 'department_ids' }
      expect(dept_filter).not_to have_key('selected_choices')
    end
  end
end
