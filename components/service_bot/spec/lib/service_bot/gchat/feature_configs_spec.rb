# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::FeatureConfigs, type: :unit do
  let(:testing_users) { nil }
  let(:space_configs) do
    {
      virtual_agent: true,
      channel_id: 123,
      testing_group: {
        start_date: '2026-01-01',
        users: testing_users
      }
    }.with_indifferent_access
  end
  let(:gchat_app) { double('InstalledApplication', configs: space_configs) }
  let(:service) { described_class.new }

  before do
    allow(Account.current).to receive(:gchat_app).and_return(gchat_app)
    allow(Account.current).to receive(:mee_va_legacy_cx?).and_return(false)
    allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
  end

  describe 'GCHAT_FEATURES' do
    it 'contains virtual_agent' do
      expect(described_class::GCHAT_FEATURES).to eq(%w[virtual_agent])
    end

    it 'is frozen' do
      expect(described_class::GCHAT_FEATURES).to be_frozen
    end
  end

  describe '#call' do
    context 'when no testing group users' do
      it 'returns feature configs array with virtual_agent' do
        result = service.call
        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result.first[:name]).to eq('virtual_agent')
      end

      it 'includes advance_va_configs in the output' do
        result = service.call
        configs = result.first[:configs]
        expect(configs[:legacy_va_customer]).to be false
        expect(configs[:opt_for_advance_va]).to be true
      end

      it 'preserves original space configs' do
        result = service.call
        configs = result.first[:configs]
        expect(configs[:virtual_agent]).to be true
        expect(configs[:channel_id]).to eq(123)
      end

      it 'does not override testing_group with user_details' do
        result = service.call
        configs = result.first[:configs]
        expect(configs[:testing_group][:users]).to be_nil
      end
    end

    context 'when testing group users are present' do
      let(:user1) { add_new_user(@account, { active: true, name: 'Test User' }) }
      let(:testing_users) { [user1.id] }

      it 'merges user_details into testing_group' do
        result = service.call
        configs = result.first[:configs]
        users = configs[:testing_group][:users]

        expect(users).to be_an(Array)
        expect(users.length).to eq(1)
        expect(users.first[:id]).to eq(user1.id)
        expect(users.first[:name]).to eq(user1.name)
        expect(users.first[:email]).to eq(user1.email)
        expect(users.first).to have_key(:is_agent)
        expect(users.first).to have_key(:avatar_url)
      end

      it 'preserves start_date in testing_group' do
        result = service.call
        configs = result.first[:configs]
        expect(configs[:testing_group][:start_date]).to eq('2026-01-01')
      end
    end

    context 'when testing group users is an empty array' do
      let(:testing_users) { [] }

      it 'does not merge user_details' do
        result = service.call
        configs = result.first[:configs]
        expect(configs[:testing_group][:users]).to eq([])
      end
    end
  end

  describe '#send(:configs, feature)' do
    it 'returns virtual_agent_configs for virtual_agent feature' do
      result = service.send(:configs, 'virtual_agent')
      expect(result).to be_a(Hash)
      expect(result[:legacy_va_customer]).to be false
    end

    it 'returns nil for unknown feature' do
      result = service.send(:configs, 'unknown_feature')
      expect(result).to be_nil
    end
  end

  describe '#send(:virtual_agent_configs)' do
    it 'deep merges space configs with advance_va_configs and testing_group_data' do
      result = service.send(:virtual_agent_configs)
      expect(result[:virtual_agent]).to be true
      expect(result[:legacy_va_customer]).to be false
      expect(result[:opt_for_advance_va]).to be true
    end
  end

  describe '#send(:advance_va_configs)' do
    it 'returns legacy_va_customer and opt_for_advance_va' do
      result = service.send(:advance_va_configs)
      expect(result).to eq({ legacy_va_customer: false, opt_for_advance_va: true })
    end

    context 'when account is legacy VA customer' do
      before { allow(Account.current).to receive(:mee_va_legacy_cx?).and_return(true) }

      it 'returns legacy_va_customer as true' do
        expect(service.send(:advance_va_configs)[:legacy_va_customer]).to be true
      end
    end
  end

  describe '#send(:testing_group_data)' do
    context 'when testing_group_users is blank' do
      it 'returns empty hash' do
        expect(service.send(:testing_group_data)).to eq({})
      end
    end

    context 'when testing_group_users is present' do
      let(:user1) { add_new_user(@account, { active: true }) }
      let(:testing_users) { [user1.id] }

      it 'returns testing_group with merged user details' do
        result = service.send(:testing_group_data)
        expect(result).to have_key(:testing_group)
        expect(result[:testing_group][:users]).to be_an(Array)
        expect(result[:testing_group][:start_date]).to eq('2026-01-01')
      end
    end
  end

  describe '#send(:testing_group_users)' do
    it 'returns nil when testing_group has no users' do
      expect(service.send(:testing_group_users)).to be_nil
    end

    context 'when testing_group has users' do
      let(:testing_users) { [1, 2] }

      it 'returns the user ids array' do
        expect(service.send(:testing_group_users)).to eq([1, 2])
      end
    end

    it 'memoizes the result' do
      service.send(:testing_group_users)
      expect(gchat_app).to have_received(:configs).at_least(:once)
      service.send(:testing_group_users)
    end
  end

  describe '#send(:user_details)' do
    let(:user1) { add_new_user(@account, { active: true, name: 'Alice' }) }
    let(:user2) { add_new_user(@account, { active: true, name: 'Bob' }) }
    let(:testing_users) { [user1.id, user2.id] }

    it 'returns user detail hashes for each user' do
      service.instance_variable_set(:@testing_group_users, testing_users)
      result = service.send(:user_details)

      expect(result.length).to eq(2)
      result.each do |detail|
        expect(detail).to have_key(:id)
        expect(detail).to have_key(:name)
        expect(detail).to have_key(:email)
        expect(detail).to have_key(:is_agent)
        expect(detail).to have_key(:avatar_url)
      end
    end

    context 'when some user ids do not exist' do
      let(:testing_users) { [user1.id, 99_999_999] }

      it 'only returns details for existing users' do
        service.instance_variable_set(:@testing_group_users, testing_users)
        result = service.send(:user_details)
        expect(result.length).to eq(1)
        expect(result.first[:id]).to eq(user1.id)
      end
    end
  end

  describe '#send(:current_space)' do
    it 'returns the gchat_app from account' do
      expect(service.send(:current_space)).to eq(gchat_app)
    end

    it 'memoizes the result' do
      service.send(:current_space)
      service.send(:current_space)
      expect(Account.current).to have_received(:gchat_app).once
    end
  end
end
