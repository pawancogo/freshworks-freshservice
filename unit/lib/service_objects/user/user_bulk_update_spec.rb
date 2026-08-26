# frozen_string_literal: true
require "#{ROOT}/lib/service_objects/user/user_bulk_update"

RSpec.describe ServiceObjects::User::UserBulkUpdate, type: :unit do
  let(:account) { double('Account') }
  let(:current_user) { double('User', id: 1) }
  let(:agent1) { double('Agent', user: user1, user_id: 101) }
  let(:agent2) { double('Agent', user: user2, user_id: 102) }
  let(:user1) { double('User', id: 101) }
  let(:user2) { double('User', id: 102) }
  let(:agents) { [agent1, agent2] }
  let(:params) { { ids: [101, 102], name: 'Test User', workload_configs: [{ module_name: 'ticket', load_limit: 5 }], work_schedule_id: 123 } }

  # Mock classes
  let(:validator_class) { class_double('AgentsBulkActionsValidation') }
  let(:validator_instance) { instance_double('AgentsBulkActionsValidation') }
  let(:delegator_class) { class_double('AgentsBulkActionsDelegator') }
  let(:delegator_instance) { instance_double('AgentsBulkActionsDelegator') }
  let(:privilege_delegator_class) { class_double('AgentPrivilegeDelegator') }
  let(:privilege_delegator_instance) { instance_double('AgentPrivilegeDelegator') }
  let(:user_update_service_class) { class_double('UserUpdateService') }
  let(:user_update_service_instance) { instance_double('UserUpdateService') }
  let(:workload_config_service_class) { class_double('ServiceObjects::UserWorkLoadConfig::UpdateWorkLoadConfig') }
  let(:workload_config_service_instance) { instance_double('ServiceObjects::UserWorkLoadConfig::UpdateWorkLoadConfig') }

  before do
    stub_const('AgentsBulkActionsValidation', validator_class)
    stub_const('AgentsBulkActionsDelegator', delegator_class)
    stub_const('AgentPrivilegeDelegator', privilege_delegator_class)
    stub_const('UserUpdateService', user_update_service_class)
    stub_const('ServiceObjects::UserWorkLoadConfig::UpdateWorkLoadConfig', workload_config_service_class)
    stub_const('Account', class_double('Account').as_stubbed_const)

    allow(Account).to receive(:current).and_return(account)
    allow(validator_class).to receive(:new).and_return(validator_instance)
    allow(delegator_class).to receive(:new).and_return(delegator_instance)
    allow(privilege_delegator_class).to receive(:new).and_return(privilege_delegator_instance)
    allow(user_update_service_class).to receive(:new).and_return(user_update_service_instance)
    allow(workload_config_service_class).to receive(:new).and_return(workload_config_service_instance)
  end

  describe '#initialize' do
    subject(:service) { described_class.new(params, agents, current_user) }

    it 'sets instance variables correctly' do
      expect(service.params).to eq(params)
      expect(service.agents).to eq(agents)
      expect(service.current_user).to eq(current_user)
      expect(service.update_failed_ids).to eq([])
    end

    it 'sets current_user to nil when not provided' do
      service = described_class.new(params, agents)
      expect(service.current_user).to be_nil
    end
  end

  describe '#call' do
    subject(:service) { described_class.new(params, agents, current_user) }

    context 'when validation passes' do
      before do
        allow(validator_instance).to receive(:invalid?).and_return(false)
        allow(delegator_instance).to receive(:invalid?).and_return(false)
        allow(privilege_delegator_instance).to receive(:invalid?).and_return(false)
        allow(user_update_service_instance).to receive(:call).and_return(true)
      end

      it 'performs bulk update' do
        expect(service).to receive(:perform_bulk_update)
        service.call
      end
    end

    context 'when validation fails' do
      it 'returns failure when validator is invalid' do
        allow(validator_instance).to receive(:invalid?).and_return(true)

        result = service.call
        expect(result[:success]).to be false
        expect(result[:item]).to eq(validator_instance)
      end

      it 'returns failure when delegator is invalid' do
        allow(validator_instance).to receive(:invalid?).and_return(false)
        allow(delegator_instance).to receive(:invalid?).and_return(true)

        result = service.call
        expect(result[:success]).to be false
        expect(result[:item]).to eq(delegator_instance)
      end

      it 'returns failure when privilege delegator is invalid for work schedule' do
        work_schedule_params = { ids: [101, 102], work_schedule_id: 123 }
        service = described_class.new(work_schedule_params, agents, current_user)

        allow(validator_instance).to receive(:invalid?).and_return(false)
        allow(delegator_instance).to receive(:invalid?).and_return(false)
        allow(privilege_delegator_instance).to receive(:invalid?).and_return(true)

        result = service.call
        expect(result[:success]).to be false
        expect(result[:item]).to eq(privilege_delegator_instance)
      end

      it 'returns failure when privilege delegator is invalid for workload configs' do
        workload_params = { ids: [101, 102], workload_configs: [{ module_name: 'ticket', load_limit: 5 }] }
        service = described_class.new(workload_params, agents, current_user)

        allow(validator_instance).to receive(:invalid?).and_return(false)
        allow(delegator_instance).to receive(:invalid?).and_return(false)
        allow(privilege_delegator_instance).to receive(:invalid?).and_return(true)

        result = service.call
        expect(result[:success]).to be false
        expect(result[:item]).to eq(privilege_delegator_instance)
      end
    end
  end

  describe '#validate_bulk_update' do
    subject(:service) { described_class.new(params, agents, current_user) }

    it 'validates parameters using AgentsBulkActionsValidation' do
      expect(validator_class).to receive(:new).with(params).and_return(validator_instance)
      allow(validator_instance).to receive(:invalid?).and_return(false)
      allow(delegator_instance).to receive(:invalid?).and_return(false)
      allow(privilege_delegator_instance).to receive(:invalid?).and_return(false)

      service.send(:validate_bulk_update)
    end

    it 'validates delegator using AgentsBulkActionsDelegator' do
      allow(validator_instance).to receive(:invalid?).and_return(false)
      expect(delegator_class).to receive(:new).with(params).and_return(delegator_instance)
      allow(delegator_instance).to receive(:invalid?).and_return(false)
      allow(privilege_delegator_instance).to receive(:invalid?).and_return(false)

      service.send(:validate_bulk_update)
    end

    it 'validates privilege delegator when work schedule is present' do
      work_schedule_params = { ids: [101, 102], work_schedule_id: 123 }
      service = described_class.new(work_schedule_params, agents, current_user)

      allow(validator_instance).to receive(:invalid?).and_return(false)
      allow(delegator_instance).to receive(:invalid?).and_return(false)
      expect(privilege_delegator_class).to receive(:new).with(work_schedule_params, current_user).and_return(privilege_delegator_instance)
      allow(privilege_delegator_instance).to receive(:invalid?).and_return(false)

      service.send(:validate_bulk_update)
    end

    it 'validates privilege delegator when workload configs are present' do
      workload_params = { ids: [101, 102], workload_configs: [{ module_name: 'ticket', load_limit: 5 }] }
      service = described_class.new(workload_params, agents, current_user)

      allow(validator_instance).to receive(:invalid?).and_return(false)
      allow(delegator_instance).to receive(:invalid?).and_return(false)
      expect(privilege_delegator_class).to receive(:new).with(workload_params, current_user).and_return(privilege_delegator_instance)
      allow(privilege_delegator_instance).to receive(:invalid?).and_return(false)

      service.send(:validate_bulk_update)
    end

    it 'does not validate privilege delegator when neither work schedule nor workload configs are present' do
      params = { ids: [101, 102], name: 'Test User' }
      service = described_class.new(params, agents, current_user)
      allow(validator_instance).to receive(:invalid?).and_return(false)
      allow(delegator_instance).to receive(:invalid?).and_return(false)
      expect(privilege_delegator_class).not_to receive(:new)

      service.send(:validate_bulk_update)
    end
  end

  describe '#work_schedule_or_workload_configs_present?' do
    subject(:service) { described_class.new(params, agents, current_user) }

    it 'returns true when work_schedule_id is present' do
      work_schedule_params = { ids: [101, 102], work_schedule_id: 123 }
      service = described_class.new(work_schedule_params, agents, current_user)

      expect(service.send(:work_schedule_or_workload_configs_present?)).to be true
    end

    it 'returns true when workload_configs is present' do
      workload_params = { ids: [101, 102], workload_configs: [{ module_name: 'ticket', load_limit: 5 }] }
      service = described_class.new(workload_params, agents, current_user)

      expect(service.send(:work_schedule_or_workload_configs_present?)).to be true
    end

    it 'returns false when neither is present' do
      params = { ids: [101, 102], name: 'Test User' }
      service = described_class.new(params, agents, current_user)
      expect(service.send(:work_schedule_or_workload_configs_present?)).to be false
    end
  end

  describe '#perform_bulk_update' do
    subject(:service) { described_class.new(params, agents, current_user) }

    context 'when updating workload configs' do
      let(:workload_params) { { ids: [101, 102], workload_configs: [{ module_name: 'ticket', load_limit: 5 }] } }
      let(:service) { described_class.new(workload_params, agents, current_user) }

      it 'calls update_users_with_workload_configs' do
        expect(service).to receive(:update_users_with_workload_configs).with(workload_params.except(:ids))
        service.send(:perform_bulk_update)
      end
    end

    context 'when updating regular user attributes' do
      it 'calls update_users' do
        params = { ids: [101, 102], work_schedule_id: 123 }
        service = described_class.new(params, agents, current_user)
        expect(service).to receive(:update_users).with(params.except(:ids))
        service.send(:perform_bulk_update)
      end
    end
  end

  describe '#workload_configs_update?' do
    subject(:service) { described_class.new(params, agents, current_user) }

    it 'returns true when workload_configs key is present' do
      service = described_class.new(params, agents, current_user)
      expect(service.send(:workload_configs_update?, params.except(:ids))).to be true
    end

    it 'returns false when workload_configs key is not present' do
      workload_params = { 'ids': [101, 102] }
      expect(service.send(:workload_configs_update?, workload_params.except(:ids))).to be false
    end
  end

  describe '#update_users_with_workload_configs' do
    let(:workload_params) { { ids: [101, 102], workload_configs: [{ module_name: 'ticket', load_limit: 5 }] } }
    let(:service) { described_class.new(workload_params, agents, current_user) }

    it 'updates workload configs for all agents' do
      allow(service).to receive(:extract_load_config).and_return({ module_name: 'ticket', load_limit: 5 })
      expect(service).to receive(:update_user_workload_config).with(agent1, { module_name: 'ticket', load_limit: 5 })
      expect(service).to receive(:update_user_workload_config).with(agent2, { module_name: 'ticket', load_limit: 5 })

      service.send(:update_users_with_workload_configs, workload_params.except(:ids))
    end

    it 'does not update when workload config is nil' do
      allow(service).to receive(:extract_load_config).and_return(nil)
      expect(service).not_to receive(:update_user_workload_config)

      service.send(:update_users_with_workload_configs, workload_params.except(:ids))
    end
  end

  describe '#update_users' do
    subject(:service) { described_class.new(params, agents, current_user) }

    it 'updates all users with the given parameters' do
      expect(service).to receive(:update_user).with(agent1, params.except(:ids))
      expect(service).to receive(:update_user).with(agent2, params.except(:ids))

      service.send(:update_users, params.except(:ids))
    end
  end

  describe '#extract_load_config' do
    subject(:service) { described_class.new(params, agents, current_user) }

    it 'extracts module_name and load_limit from workload configs' do
      workload_configs = [{ module_name: 'ticket', load_limit: 5 }]
      result = service.send(:extract_load_config, workload_configs)
      expect(result).to eq({ module_name: 'ticket', load_limit: 5 })
    end

    it 'returns nil when workload_configs is not an array' do
      result = service.send(:extract_load_config, 'invalid')
      expect(result).to be_nil
    end

    it 'returns nil when workload_configs array is empty' do
      result = service.send(:extract_load_config, [])
      expect(result).to be_nil
    end
  end

  describe '#update_user_workload_config' do
    subject(:service) { described_class.new(params, agents, current_user) }
    let(:workload_config) { { module_name: 'ticket', load_limit: 5 } }

    it 'calls UpdateWorkLoadConfig service and adds user_id to failed_ids on failure' do
      allow(workload_config_service_class).to receive(:new).and_return(workload_config_service_instance)
      allow(workload_config_service_instance).to receive(:call).and_return(false)

      service.send(:update_user_workload_config, agent1, workload_config)

      expect(workload_config_service_class).to have_received(:new).with(
        user: user1,
        module_name: 'ticket',
        load_limit: 5
      )
      expect(service.update_failed_ids).to include(agent1.user_id)
    end

    it 'does not add user_id to failed_ids on success' do
      allow(workload_config_service_class).to receive(:new).and_return(workload_config_service_instance)
      allow(workload_config_service_instance).to receive(:call).and_return(true)

      service.send(:update_user_workload_config, agent1, workload_config)

      expect(service.update_failed_ids).not_to include(agent1.user_id)
    end
  end

  describe '#update_user' do
    subject(:service) { described_class.new(params, agents, current_user) }
    let(:user_params) { { name: 'Test User' } }

    it 'calls UserUpdateService and adds user_id to failed_ids on failure' do
      allow(user_update_service_instance).to receive(:call).and_return(false)

      service.send(:update_user, agent1, user_params)

      expect(user_update_service_class).to have_received(:new).with(
        user_params: user_params,
        user_id: agent1.user_id
      )
      expect(service.update_failed_ids).to include(agent1.user_id)
    end

    it 'does not add user_id to failed_ids on success' do
      allow(user_update_service_instance).to receive(:call).and_return(true)

      service.send(:update_user, agent1, user_params)

      expect(service.update_failed_ids).not_to include(agent1.user_id)
    end
  end
end
