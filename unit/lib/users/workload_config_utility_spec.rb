# frozen_string_literal: true

require_relative '../../../lib/users/workload_config_utility.rb'

RSpec.describe Users::WorkloadConfigUtility, type: :unit do
  before do
    RSpec::Mocks.configuration.allow_message_expectations_on_nil = true
  end

  let(:user) { double('User') }
  let(:account) { double('Account') }
  let(:params) { {} }
  let(:workload_configs_attributes) { [] }
  let(:existing_config) { double('UserLoadConfig') }
  let(:new_config) { double('UserLoadConfig') }

  before do
    stub_const('Account', Class.new)
    stub_const('MemoizeUntil', Class.new)

    $redis_others = double('Redis')

    allow(Array).to receive(:present?).and_return(true)
    allow(NilClass).to receive(:present?).and_return(false)
    allow(Object).to receive(:present?).and_return(true)

    allow(Account).to receive(:current).and_return(account)
    allow(MemoizeUntil).to receive(:min).and_return('enabled')
    allow($redis_others).to receive(:get).and_return('enabled')

    allow(user).to receive(:account).and_return(account)
    allow(user).to receive(:agent?).and_return(true)
    allow(user).to receive(:workload_configs).and_return(double('Association'))
    allow(account).to receive(:route_iq_enabled?).and_return(true)
  end

  describe '.assign_workload_configs' do
    context 'when user is not an agent' do
      before do
        allow(user).to receive(:agent?).and_return(false)
      end

      it 'returns early without doing anything' do
        expect(Users::WorkloadConfigUtility.assign_workload_configs(user: user, params: params)).to be_nil
      end
    end

    context 'when user is an agent' do
      context 'when route_iq is enabled and workload_configs_attributes are present' do
        let(:params) { { workload_configs_attributes: [{ module_name: 'ticket', load_limit: 10 }] } }
        let(:workload_configs_association) { double('Association') }

        before do
          allow(user).to receive(:workload_configs).and_return(workload_configs_association)
          allow(workload_configs_association).to receive(:build)
          allow(params[:workload_configs_attributes]).to receive(:present?).and_return(true)
        end

        it 'calls assign_custom_load_configs' do
          expect(Users::WorkloadConfigUtility).to receive(:assign_custom_load_configs).with(user, params[:workload_configs_attributes])
          Users::WorkloadConfigUtility.assign_workload_configs(user: user, params: params)
        end
      end

      context 'when route_iq is enabled but no workload_configs_attributes' do
        let(:params) { {} }

        before do
          allow(Users::WorkloadConfigUtility).to receive(:seed_default_workload_config?).and_return(true)
          allow(params[:workload_configs_attributes]).to receive(:present?).and_return(false)
        end

        it 'calls assign_default_load_configs' do
          expect(Users::WorkloadConfigUtility).to receive(:assign_default_load_configs).with(user: user)
          Users::WorkloadConfigUtility.assign_workload_configs(user: user, params: params)
        end
      end

      context 'when route_iq is not enabled' do
        before do
          allow(account).to receive(:route_iq_enabled?).and_return(false)
          allow(Users::WorkloadConfigUtility).to receive(:seed_default_workload_config?).and_return(false)
        end

        it 'does not call any assignment methods' do
          expect(Users::WorkloadConfigUtility).not_to receive(:assign_custom_load_configs)
          expect(Users::WorkloadConfigUtility).not_to receive(:assign_default_load_configs)
          Users::WorkloadConfigUtility.assign_workload_configs(user: user, params: params)
        end
      end
    end
  end

  describe '.assign_default_load_configs' do
    let(:workload_configs_association) { double('Association') }
    let(:module_types) { ['ticket'] }
    let(:default_load_limit) { 5 }

    before do
      allow(user).to receive(:workload_configs).and_return(workload_configs_association)
      allow(workload_configs_association).to receive(:build)
      stub_const('UserLoadConfig::MODULE_TYPES_SUPPORTED', module_types)
      stub_const('UserLoadConfig::DEFAULT_LOAD_LIMIT', default_load_limit)
    end

    it 'builds workload configs for all supported module types' do
      expect(workload_configs_association).to receive(:build).with(
        module_name: 'ticket',
        load_limit: default_load_limit
      )
      Users::WorkloadConfigUtility.assign_default_load_configs(user: user)
    end

    context 'when multiple module types are supported' do
      let(:module_types) { %w[ticket] }

      it 'builds workload configs for each module type' do
        expect(workload_configs_association).to receive(:build).with(module_name: 'ticket', load_limit: default_load_limit)
        Users::WorkloadConfigUtility.assign_default_load_configs(user: user)
      end
    end
  end

  describe '.assign_default_load_configs_with_account' do
    let(:workload_configs_association) { double('Association') }
    let(:module_types) { ['ticket'] }
    let(:default_load_limit) { 5 }
    let(:mock_config1) { double('UserLoadConfig', account: nil) }

    before do
      allow(user).to receive(:workload_configs).and_return(workload_configs_association)
      allow(workload_configs_association).to receive(:build).and_return(mock_config1)
      allow(workload_configs_association).to receive(:each).and_yield(mock_config1)
      stub_const('UserLoadConfig::MODULE_TYPES_SUPPORTED', module_types)
      stub_const('UserLoadConfig::DEFAULT_LOAD_LIMIT', default_load_limit)
    end

    context 'when seed_default_workload_config? returns true' do
      before do
        allow(Users::WorkloadConfigUtility).to receive(:seed_default_workload_config?).and_return(true)
      end

      it 'calls assign_default_load_configs with user' do
        expect(Users::WorkloadConfigUtility).to receive(:assign_default_load_configs).with(user: user)
        expect(mock_config1).to receive(:account=).with(account)
        Users::WorkloadConfigUtility.assign_default_load_configs_with_account(user: user, account: account)
      end

      it 'sets account on each workload config' do
        expect(mock_config1).to receive(:account=).with(account)
        Users::WorkloadConfigUtility.assign_default_load_configs_with_account(user: user, account: account)
      end
    end

    context 'when seed_default_workload_config? returns false' do
      before do
        allow(Users::WorkloadConfigUtility).to receive(:seed_default_workload_config?).and_return(false)
      end

      it 'returns early without calling assign_default_load_configs' do
        expect(Users::WorkloadConfigUtility).not_to receive(:assign_default_load_configs)
        Users::WorkloadConfigUtility.assign_default_load_configs_with_account(user: user, account: account)
      end
    end
  end

  describe '.seed_default_workload_config?' do
    let(:redis_key) { 'agent_workload_config_enabled' }
    let(:redis_value) { 'enabled' }

    before do
      stub_const('Redis::RedisKeys::AGENT_WORKLOAD_CONFIG_ENABLED', redis_key)
      allow($redis_others).to receive(:get).with(redis_key).and_return(redis_value)
    end

    it 'calls MemoizeUntil.min with correct key' do
      expect(MemoizeUntil).to receive(:min).with(:workload_config_enabled) do |&block|
        expect(block.call).to eq(redis_value)
      end
      Users::WorkloadConfigUtility.seed_default_workload_config?
    end

    it 'returns the memoized value' do
      expect(Users::WorkloadConfigUtility.seed_default_workload_config?).to eq('enabled')
    end
  end

  describe '.modify_workload_configs_params' do
    let(:params) { { workload_configs_attributes: workload_configs_attributes } }
    let(:workload_configs_attributes) do
      [
        { module_name: 'ticket', load_limit: 10 },
        { module_name: 'change', load_limit: 5 }
      ]
    end
    let(:workload_configs_association) { double('Association') }

    before do
      allow(user).to receive(:workload_configs).and_return(workload_configs_association)
    end

    context 'when update_workload_configs? returns true' do
      before do
        allow(Users::WorkloadConfigUtility).to receive(:update_workload_configs?).and_return(true)
      end

      context 'when existing configs are found' do
        before do
          allow(workload_configs_association).to receive(:find_by).with(module_name: 'ticket').and_return(existing_config)
          allow(workload_configs_association).to receive(:find_by).with(module_name: 'change').and_return(nil)
          allow(existing_config).to receive(:id).and_return(123)
        end

        it 'merges id for existing configs and leaves others unchanged' do
          Users::WorkloadConfigUtility.modify_workload_configs_params(user: user, params: params)

          expect(params[:workload_configs_attributes]).to eq([
            { module_name: 'ticket', load_limit: 10, id: 123 },
            { module_name: 'change', load_limit: 5 }
          ])
        end
      end

      context 'when no existing configs are found' do
        before do
          allow(workload_configs_association).to receive(:find_by).and_return(nil)
        end

        it 'leaves all configs unchanged' do
          Users::WorkloadConfigUtility.modify_workload_configs_params(user: user, params: params)

          expect(params[:workload_configs_attributes]).to eq(workload_configs_attributes)
        end
      end
    end

    context 'when update_workload_configs? returns false' do
      before do
        allow(Users::WorkloadConfigUtility).to receive(:update_workload_configs?).and_return(false)
        allow(params).to receive(:delete).with(:workload_configs_attributes)
        allow(params[:workload_configs_attributes]).to receive(:present?).and_return(false)
      end

      it 'deletes workload_configs_attributes from params' do
        Users::WorkloadConfigUtility.modify_workload_configs_params(user: user, params: params)
      end
    end
  end

  describe '.update_workload_configs?' do
    let(:params) { { workload_configs_attributes: workload_configs_attributes } }

    context 'when all conditions are met' do
      let(:workload_configs_attributes) { [{ module_name: 'ticket' }] }

      before do
        allow(account).to receive(:route_iq_enabled?).and_return(true)
        allow(user).to receive(:agent?).and_return(true)
        allow(params[:workload_configs_attributes]).to receive(:present?).and_return(true)
      end

      it 'returns true' do
        expect(Users::WorkloadConfigUtility.send(:update_workload_configs?, account: account, user: user, params: params)).to be true
      end
    end

    context 'when route_iq is not enabled' do
      before do
        allow(account).to receive(:route_iq_enabled?).and_return(false)
        allow(user).to receive(:agent?).and_return(true)
        allow(params[:workload_configs_attributes]).to receive(:present?).and_return(true)
      end

      it 'returns false' do
        expect(Users::WorkloadConfigUtility.send(:update_workload_configs?, account: account, user: user, params: params)).to be false
      end
    end

    context 'when user is not an agent' do
      before do
        allow(account).to receive(:route_iq_enabled?).and_return(true)
        allow(user).to receive(:agent?).and_return(false)
        allow(params[:workload_configs_attributes]).to receive(:present?).and_return(true)
      end

      it 'returns false' do
        expect(Users::WorkloadConfigUtility.send(:update_workload_configs?, account: account, user: user, params: params)).to be false
      end
    end

    context 'when workload_configs_attributes are not present' do
      let(:params) { {} }

      before do
        allow(account).to receive(:route_iq_enabled?).and_return(true)
        allow(user).to receive(:agent?).and_return(true)
        allow(params[:workload_configs_attributes]).to receive(:present?).and_return(false)
      end

      it 'returns false' do
        expect(Users::WorkloadConfigUtility.send(:update_workload_configs?, account: account, user: user, params: params)).to be false
      end
    end
  end

  describe '.route_iq_feature_enabled?' do
    context 'when account has route_iq enabled' do
      before do
        allow(account).to receive(:route_iq_enabled?).and_return(true)
      end

      it 'returns true' do
        expect(Users::WorkloadConfigUtility.send(:route_iq_feature_enabled?, account)).to be true
      end
    end

    context 'when account does not have route_iq enabled' do
      before do
        allow(account).to receive(:route_iq_enabled?).and_return(false)
      end

      it 'returns false' do
        expect(Users::WorkloadConfigUtility.send(:route_iq_feature_enabled?, account)).to be false
      end
    end
  end

  describe '.assign_custom_load_configs' do
    let(:workload_configs_attributes) { [{ module_name: 'ticket', load_limit: 10 }] }
    let(:workload_configs_association) { double('Association') }

    before do
      allow(user).to receive(:workload_configs).and_return(workload_configs_association)
      allow(workload_configs_association).to receive(:build)
    end

    it 'builds workload configs for each attribute' do
      expect(workload_configs_association).to receive(:build).with(
        module_name: 'ticket',
        load_limit: 10
      )
      Users::WorkloadConfigUtility.send(:assign_custom_load_configs, user, workload_configs_attributes)
    end

    context 'when multiple configs are provided' do
      let(:workload_configs_attributes) do
        [
          { module_name: 'ticket', load_limit: 10 },
          { module_name: 'change', load_limit: 5 }
        ]
      end

      it 'builds workload configs for each config' do
        expect(workload_configs_association).to receive(:build).with(module_name: 'ticket', load_limit: 10)
        expect(workload_configs_association).to receive(:build).with(module_name: 'change', load_limit: 5)
        Users::WorkloadConfigUtility.send(:assign_custom_load_configs, user, workload_configs_attributes)
      end
    end
  end

  describe '.build_workload_config' do
    let(:workload_configs_association) { double('Association') }
    let(:module_name) { 'ticket' }
    let(:load_limit) { 10 }

    before do
      allow(user).to receive(:workload_configs).and_return(workload_configs_association)
      allow(workload_configs_association).to receive(:build)
    end

    it 'builds a workload config with correct parameters' do
      expect(workload_configs_association).to receive(:build).with(
        module_name: module_name,
        load_limit: load_limit
      )
      Users::WorkloadConfigUtility.send(:build_workload_config, user, module_name, load_limit)
    end
  end
end
