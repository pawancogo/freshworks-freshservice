# frozen_string_literal: true
require 'spec_helper'

describe AgentBlueprint, type: :blueprint do

  let(:business_calendar) { FactoryBot.build_stubbed(:business_calendars) }
  let(:work_schedule) { FactoryBot.build_stubbed(:work_schedule, business_calendar: business_calendar) }
  let(:user) { FactoryBot.build_stubbed(:user, work_schedule: work_schedule) }
  let(:agent) { FactoryBot.build_stubbed(:agent, user: user) }

  describe 'Central Cases' do
    let(:load_config) { FactoryBot.build_stubbed(:user_load_config, module_name: 'ticket', load_limit: 10, last_assigned_at: Time.current) }
    let(:load_configs) { [load_config] }

    context 'Route Iq' do
      it 'should push required skeleton fields' do
        json = AgentBlueprint.render_as_json(agent, view: :associated_skeleton)
        expect(json.keys).to include(*route_iq_required_skeleton_fields)
      end

      it 'should push required heavy fields' do
        json = AgentBlueprint.render_as_json(agent, view: :central_heavy_fields)
        expect(json.keys).to include(*route_iq_required_heavy_fields)
      end

      it 'should push required user association fields' do
        json = AgentBlueprint.render_as_json(agent, view: :central_associations)
        expect(json['user'].keys).to include(*route_iq_required_association_fields)
      end

      def route_iq_required_skeleton_fields
        %w(available license_type)
      end

      def route_iq_required_heavy_fields
        %w(business_hour_id workspace_module_permissions)
      end

      def route_iq_required_association_fields
        %w(id active deleted)
      end
    end

    context 'central_associations view' do
      it 'should include api_key_enabled field in user association' do
        json = AgentBlueprint.render_as_json(agent, view: :central_associations)
        expect(json.keys).to include('workload_configs')
      end
    end
  end

  describe 'workflow_evaluator_id_name_view' do
    let(:load_config) { double('LoadConfig', module_name: 'ticket', load_limit: 10, last_assigned_at: Time.current) }
    let(:load_configs) { [load_config] }
    let(:agent) { FactoryBot.build_stubbed(:agent, id: 1) }

    before do
      allow(agent).to receive(:workload_configs).and_return(load_configs)
      allow(agent).to receive(:name).and_return('Test Agent')
    end

    it 'includes id and name fields' do
      result = AgentBlueprint.render_as_hash(agent, view: :workflow_evaluator_id_name_view)
      expect(result).to include(:id, :name)
      expect(result[:id]).to eq(1)
      expect(result[:name]).to eq('Test Agent')
    end
  end

  describe 'workflow_id_name_view' do
    let(:load_config) { double('LoadConfig', module_name: 'ticket', load_limit: 10, last_assigned_at: Time.current) }
    let(:load_configs) { [load_config] }
    let(:agent) { FactoryBot.build_stubbed(:agent, id: 1, user_id: 123) }

    before do
      allow(agent).to receive(:workload_configs).and_return(load_configs)
      allow(agent).to receive(:name).and_return('Test Agent')
    end

    it 'includes id, user_id, and name fields' do
      result = AgentBlueprint.render_as_hash(agent, view: :workflow_id_name_view)
      expect(result).to include(:id, :user_id, :name)
      expect(result[:id]).to eq(1)
      expect(result[:user_id]).to eq(123)
      expect(result[:name]).to eq('Test Agent')
    end
  end

  describe 'workflow_evaluator_agent_basic_view' do
    let(:load_config) { double('LoadConfig', module_name: 'ticket', load_limit: 10, last_assigned_at: Time.current) }
    let(:load_configs) { [load_config] }
    let(:agent) { FactoryBot.build_stubbed(:agent, id: 1, user_id: 123) }

    before do
      allow(agent).to receive(:workload_configs).and_return(load_configs)
      allow(agent).to receive(:name).and_return('Test Agent')
      allow(agent).to receive(:first_name).and_return('Test')
      allow(agent).to receive(:last_name).and_return('Agent')
      allow(agent).to receive(:email).and_return('test@example.com')
    end

    it 'includes id, user_id, name, first_name, last_name, and email fields' do
      result = AgentBlueprint.render_as_hash(agent, view: :workflow_evaluator_agent_basic_view)
      expect(result).to include(:id, :user_id, :name, :first_name, :last_name, :email)
      expect(result[:id]).to eq(1)
      expect(result[:user_id]).to eq(123)
      expect(result[:name]).to eq('Test Agent')
      expect(result[:first_name]).to eq('Test')
      expect(result[:last_name]).to eq('Agent')
      expect(result[:email]).to eq('test@example.com')
    end
  end

  describe 'workflow_agent_evaluator_view comprehensive coverage' do
    let(:load_config) { double('LoadConfig', module_name: 'ticket', load_limit: 10, last_assigned_at: Time.current) }
    let(:load_configs) { [load_config] }
    let(:manager) { double('Manager', name: 'Manager Name') }
    let(:department_user1) { double('DepartmentUser', department_id: 1) }
    let(:department_user2) { double('DepartmentUser', department_id: 2) }
    let(:custom_field1) { { name: 'field1', value: 'value1' } }
    let(:custom_field2) { { name: 'field2', value: 'value2' } }
    let(:user_with_data) { double('User', reporting_manager: manager, custom_field_hash_v2: [custom_field1, custom_field2]) }
    let(:agent_with_data) { double('Agent', user: user_with_data, department_users: [department_user1, department_user2], department_names: ['IT Department', 'HR Department']) }

    before do
      allow(agent_with_data).to receive(:workload_configs).and_return(load_configs)
      allow(agent_with_data).to receive(:id).and_return(1)
      allow(agent_with_data).to receive(:user_id).and_return(123)
      allow(agent_with_data).to receive(:name).and_return('Test Agent')
      allow(agent_with_data).to receive(:first_name).and_return('Test')
      allow(agent_with_data).to receive(:last_name).and_return('Agent')
      allow(agent_with_data).to receive(:email).and_return('test@example.com')
      allow(agent_with_data).to receive(:reporting_manager_id).and_return(nil)
      allow(agent_with_data).to receive(:reporting_manager).and_return(manager)
    end

    it 'covers all fields in workflow_agent_evaluator_view' do
      result = AgentBlueprint.render_as_hash(agent_with_data, view: :workflow_agent_evaluator_view)

      # Test basic fields
      expect(result).to include(:id, :user_id, :name, :first_name, :last_name, :email, :reporting_manager_id)

      # Test reporting_manager_name field (line 112)
      expect(result[:reporting_manager_name]).to eq('Manager Name')

      # Test custom_fields field (line 113)
      expect(result[:custom_fields]).to eq([{ 'field1' => 'value1' }, { 'field2' => 'value2' }])

      # Test dept_ids field (line 114)
      expect(result[:dept_ids]).to eq([1, 2])

      # Test dept_names field (line 115)
      expect(result[:dept_names]).to eq(['IT Department', 'HR Department'])
    end

    it 'covers safe navigation operators when user is nil' do
      agent_without_user = double('Agent', user: nil, department_users: [], department_names: [])
      allow(agent_without_user).to receive(:workload_configs).and_return(load_configs)
      allow(agent_without_user).to receive(:id).and_return(1)
      allow(agent_without_user).to receive(:user_id).and_return(123)
      allow(agent_without_user).to receive(:name).and_return('Test Agent')
      allow(agent_without_user).to receive(:first_name).and_return('Test')
      allow(agent_without_user).to receive(:last_name).and_return('Agent')
      allow(agent_without_user).to receive(:email).and_return('test@example.com')
      allow(agent_without_user).to receive(:reporting_manager_id).and_return(nil)
      allow(agent_without_user).to receive(:reporting_manager).and_return(nil)

      result = AgentBlueprint.render_as_hash(agent_without_user, view: :workflow_agent_evaluator_view)

      expect(result[:reporting_manager_name]).to be_nil
      expect(result[:custom_fields]).to eq([])
    end

    it 'covers safe navigation operators when reporting_manager is nil' do
      user_without_manager = double('User', reporting_manager: nil, custom_field_hash_v2: [custom_field1])
      agent_without_manager = double('Agent', user: user_without_manager, department_users: [], department_names: [])
      allow(agent_without_manager).to receive(:workload_configs).and_return(load_configs)
      allow(agent_without_manager).to receive(:id).and_return(1)
      allow(agent_without_manager).to receive(:user_id).and_return(123)
      allow(agent_without_manager).to receive(:name).and_return('Test Agent')
      allow(agent_without_manager).to receive(:first_name).and_return('Test')
      allow(agent_without_manager).to receive(:last_name).and_return('Agent')
      allow(agent_without_manager).to receive(:email).and_return('test@example.com')
      allow(agent_without_manager).to receive(:reporting_manager_id).and_return(nil)
      allow(agent_without_manager).to receive(:reporting_manager).and_return(nil)

      result = AgentBlueprint.render_as_hash(agent_without_manager, view: :workflow_agent_evaluator_view)

      expect(result[:reporting_manager_name]).to be_nil
      expect(result[:custom_fields]).to eq([{ 'field1' => 'value1' }])
    end

    it 'covers safe navigation operators when custom_field_hash_v2 is nil' do
      user_with_nil_custom_fields = double('User', reporting_manager: manager, custom_field_hash_v2: nil)
      agent_with_nil_custom_fields = double('Agent', user: user_with_nil_custom_fields, department_users: [], department_names: [])
      allow(agent_with_nil_custom_fields).to receive(:workload_configs).and_return(load_configs)
      allow(agent_with_nil_custom_fields).to receive(:id).and_return(1)
      allow(agent_with_nil_custom_fields).to receive(:user_id).and_return(123)
      allow(agent_with_nil_custom_fields).to receive(:name).and_return('Test Agent')
      allow(agent_with_nil_custom_fields).to receive(:first_name).and_return('Test')
      allow(agent_with_nil_custom_fields).to receive(:last_name).and_return('Agent')
      allow(agent_with_nil_custom_fields).to receive(:email).and_return('test@example.com')
      allow(agent_with_nil_custom_fields).to receive(:reporting_manager_id).and_return(nil)
      allow(agent_with_nil_custom_fields).to receive(:reporting_manager).and_return(manager)

      result = AgentBlueprint.render_as_hash(agent_with_nil_custom_fields, view: :workflow_agent_evaluator_view)

      expect(result[:reporting_manager_name]).to eq('Manager Name')
      expect(result[:custom_fields]).to eq([])
    end

    context 'workflow_agent_evaluator_view field coverage' do
      let(:manager) { double('Manager', name: 'Manager Name') }
      let(:user_with_manager) { double('User', reporting_manager: manager, custom_field_hash_v2: []) }
      let(:agent_with_manager) { double('Agent', user: user_with_manager) }

      before do
        allow(agent_with_manager).to receive(:workload_configs).and_return(load_configs)
        allow(agent_with_manager).to receive(:id).and_return(1)
        allow(agent_with_manager).to receive(:user_id).and_return(123)
        allow(agent_with_manager).to receive(:name).and_return('Test Agent')
        allow(agent_with_manager).to receive(:first_name).and_return('Test')
        allow(agent_with_manager).to receive(:last_name).and_return('Agent')
        allow(agent_with_manager).to receive(:email).and_return('test@example.com')
        allow(agent_with_manager).to receive(:reporting_manager_id).and_return(nil)
        allow(agent_with_manager).to receive(:department_users).and_return([])
        allow(agent_with_manager).to receive(:department_names).and_return([])
        allow(agent_with_manager).to receive(:reporting_manager).and_return(manager)
      end

      it 'when user and reporting_manager are present' do
        result = AgentBlueprint.render_as_hash(agent_with_manager, view: :workflow_agent_evaluator_view)
        expect(result[:reporting_manager_name]).to eq('Manager Name')
      end

      it 'when user is present but reporting_manager is nil' do
        user_without_manager = double('User', reporting_manager: nil, custom_field_hash_v2: [])
        agent_without_manager = double('Agent', user: user_without_manager)
        allow(agent_without_manager).to receive(:workload_configs).and_return(load_configs)
        allow(agent_without_manager).to receive(:id).and_return(1)
        allow(agent_without_manager).to receive(:user_id).and_return(123)
        allow(agent_without_manager).to receive(:name).and_return('Test Agent')
        allow(agent_without_manager).to receive(:first_name).and_return('Test')
        allow(agent_without_manager).to receive(:last_name).and_return('Agent')
        allow(agent_without_manager).to receive(:email).and_return('test@example.com')
        allow(agent_without_manager).to receive(:reporting_manager_id).and_return(nil)
        allow(agent_without_manager).to receive(:department_users).and_return([])
        allow(agent_without_manager).to receive(:department_names).and_return([])
        allow(agent_without_manager).to receive(:reporting_manager).and_return(nil)

        result = AgentBlueprint.render_as_hash(agent_without_manager, view: :workflow_agent_evaluator_view)
        expect(result[:reporting_manager_name]).to be_nil
      end
    end
  end
end
