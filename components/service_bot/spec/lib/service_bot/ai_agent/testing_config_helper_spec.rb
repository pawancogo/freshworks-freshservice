# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe ServiceBot::AiAgent::TestingConfigHelper, type: :unit do
  let(:account) { Account.current }
  let(:ai_agent) { create_ai_agent }
  let(:user) { create_dummy_customer }
  let(:new_user) { FactoryBot.create(:user, account: account, email: Faker::Internet.email, user_role: SpecConstants::CUSTOM_ROLE) }
  let(:testing_config_service) { instance_double(ServiceBot::AiAgent::Services::TestingConfigService) }

  let(:test_class) do
    Class.new do
      include ServiceBot::AiAgent::TestingConfigHelper

      attr_reader :mapping, :ai_agent, :params

      def initialize(mapping:, ai_agent:, params:)
        @mapping = mapping
        @ai_agent = ai_agent
        @params = params.with_indifferent_access
      end

      def channel_type
        'support_portal'
      end
    end
  end

  let(:mapping) do
    build_ai_agent_channel_mapping(
      ai_agent_id: ai_agent.id,
      channel: :support_portal,
      channel_instance_id: '29'
    )
  end

  let(:params) { { testing_mode: true, testing_group: { users: [user.id] } } }

  let(:helper) { test_class.new(mapping: mapping, ai_agent: ai_agent, params: params) }

  before do
    account.make_current
    User.current = user
    allow(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:clear_cache)
    allow(testing_config_service).to receive(:disable_testing_mode)
    allow(testing_config_service).to receive(:set_activation_reminder)
    allow(SidekiqWorker).to receive(:enqueue)
  end

  describe '#testing_mode_enabled?' do
    context 'when testing_mode is true' do
      before do
        mapping.testing_mode = true
      end

      it 'returns true' do
        expect(helper.testing_mode_enabled?).to be true
      end
    end

    context 'when testing_mode is false' do
      before do
        mapping.testing_mode = false
      end

      it 'returns false' do
        expect(helper.testing_mode_enabled?).to be false
      end
    end

    context 'when testing_mode is nil' do
      before do
        allow(mapping).to receive(:testing_mode).and_return(nil)
      end

      it 'returns false' do
        expect(helper.testing_mode_enabled?).to be false
      end
    end
  end

  describe '#update_testing_mode' do
    context 'when params has testing_mode true' do
      let(:params) { { testing_mode: true } }

      it 'sets mapping.testing_mode to true' do
        helper.update_testing_mode
        expect(mapping.testing_mode).to be true
      end
    end

    context 'when params has testing_mode false' do
      let(:params) { { testing_mode: false } }

      it 'sets mapping.testing_mode to false' do
        helper.update_testing_mode
        expect(mapping.testing_mode).to be false
      end
    end

    context 'when params does not have testing_mode' do
      let(:params) { {} }

      it 'sets mapping.testing_mode to false' do
        helper.update_testing_mode
        expect(mapping.testing_mode).to be false
      end
    end
  end

  describe '#testing_mode_disabled_in_params?' do
    context 'when testing_mode is explicitly false' do
      let(:params) { { testing_mode: false } }

      it 'returns true' do
        expect(helper.testing_mode_disabled_in_params?).to be true
      end
    end

    context 'when testing_mode is true' do
      let(:params) { { testing_mode: true } }

      it 'returns false' do
        expect(helper.testing_mode_disabled_in_params?).to be false
      end
    end

    context 'when testing_mode is not in params' do
      let(:params) { {} }

      it 'returns false' do
        expect(helper.testing_mode_disabled_in_params?).to be false
      end
    end
  end

  describe '#testing_mode_being_activated?' do
    context 'when params has testing_mode true and mapping has false' do
      let(:params) { { testing_mode: true } }

      before do
        mapping.testing_mode = false
      end

      it 'returns true' do
        expect(helper.testing_mode_being_activated?).to be true
      end
    end

    context 'when both params and mapping have testing_mode true' do
      let(:params) { { testing_mode: true } }

      before do
        mapping.testing_mode = true
      end

      it 'returns false' do
        expect(helper.testing_mode_being_activated?).to be false
      end
    end
  end

  describe '#new_users' do
    context 'when params has new users' do
      let(:params) { { testing_group: { users: [user.id, new_user.id] } } }

      before do
        mapping.testing_group = { users: [user.id] }
      end

      it 'returns users that are in params but not in current users' do
        expect(helper.new_users).to eq([new_user.id])
      end
    end

    context 'when params has same users as current' do
      let(:params) { { testing_group: { users: [user.id] } } }

      before do
        mapping.testing_group = { users: [user.id] }
      end

      it 'returns empty array' do
        expect(helper.new_users).to eq([])
      end
    end
  end

  describe '#current_users' do
    context 'when mapping has testing_group with users' do
      before do
        mapping.testing_group = { users: [1, 2, 3] }
      end

      it 'returns users from testing_group' do
        expect(helper.current_users).to eq([1, 2, 3])
      end
    end

    context 'when mapping has no testing_group' do
      before do
        allow(mapping).to receive(:testing_group).and_return({})
      end

      it 'returns empty array' do
        expect(helper.current_users).to eq([])
      end
    end
  end

  describe '#users_from_params' do
    context 'with users in params' do
      let(:params) { { testing_group: { users: [1, 2, 3] } } }

      it 'returns users from params' do
        expect(helper.users_from_params).to eq([1, 2, 3])
      end
    end

    context 'without testing_group in params' do
      let(:params) { {} }

      it 'returns empty array' do
        expect(helper.users_from_params).to eq([])
      end
    end

    context 'with nil users in params' do
      let(:params) { { testing_group: { users: nil } } }

      it 'returns empty array' do
        expect(helper.users_from_params).to eq([])
      end
    end
  end

  describe '#update_users' do
    context 'when users_from_params is not empty' do
      let(:params) { { testing_group: { users: [user.id, new_user.id] } } }

      it 'updates mapping.testing_group with unique users' do
        helper.update_users
        expect(mapping.testing_group[:users]).to contain_exactly(user.id, new_user.id)
      end

      it 'calls testing_config_service.clear_cache after merging users' do
        expect(testing_config_service).to receive(:clear_cache)
        helper.update_users
      end
    end

    context 'when users_from_params is empty' do
      let(:params) { { testing_group: { users: [] } } }

      it 'does not update mapping' do
        expect(mapping).not_to receive(:testing_group=)
        helper.update_users
      end

      it 'does not call clear_cache' do
        expect(testing_config_service).not_to receive(:clear_cache)
        helper.update_users
      end
    end
  end

  describe '#disable_testing_mode' do
    before do
      mapping.testing_mode = true
      mapping.testing_group = { users: [user.id] }
    end

    it 'sets mapping.testing_mode to false' do
      helper.disable_testing_mode
      expect(mapping.testing_mode).to be false
    end

    it 'sets end_date in testing_group' do
      helper.disable_testing_mode
      expect(mapping.testing_group[:end_date]).to be_present
    end
  end

  describe '#schedule_activation_reminder' do
    it 'calls testing_config_service.set_activation_reminder' do
      expect(testing_config_service).to receive(:set_activation_reminder)
      helper.schedule_activation_reminder
    end
  end

  describe '#send_notifications' do
    context 'when notification_users is empty' do
      before do
        allow(helper).to receive(:notification_users).and_return([])
      end

      it 'does not enqueue worker' do
        expect(SidekiqWorker).not_to receive(:enqueue)
        helper.send_notifications
      end
    end

    context 'when notification_users is present' do
      before do
        allow(helper).to receive(:notification_users).and_return([user.id])
      end

      it 'enqueues VaTestingUserNotificationWorker' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          hash_including(users: [user.id], platform: 'support_portal')
        )
        helper.send_notifications
      end
    end
  end

  describe '#update_start_date' do
    context 'when testing_mode is being activated' do
      let(:params) { { testing_mode: true } }

      before do
        mapping.testing_mode = false
      end

      it 'sets start_date in testing_group' do
        helper.update_start_date
        expect(mapping.testing_group[:start_date]).to be_present
      end

      it 'sets end_date to nil' do
        helper.update_start_date
        expect(mapping.testing_group[:end_date]).to be_nil
      end
    end

    context 'when testing_mode is not being activated' do
      let(:params) { { testing_mode: true } }

      before do
        mapping.testing_mode = true
      end

      it 'does not update testing_group' do
        helper.update_start_date
        expect(mapping.testing_group[:start_date]).to be_nil
      end
    end
  end

  describe '#set_deployed_info' do
    it 'sets deployed_at to current time' do
      helper.set_deployed_info
      expect(mapping.deployed_at).to be_present
    end

    it 'sets deployed_by to current user id' do
      helper.set_deployed_info
      expect(mapping.deployed_by).to eq(user.id)
    end
  end

  describe '#testing_config_service' do
    it 'creates TestingConfigService with correct params' do
      expect(ServiceBot::AiAgent::Services::TestingConfigService).to receive(:new).with(
        channel_type: 'support_portal',
        channel_instance_id: '29',
        ai_agent_id: ai_agent.id
      )
      helper.testing_config_service
    end

    it 'caches the service' do
      helper.testing_config_service
      helper.testing_config_service
      expect(ServiceBot::AiAgent::Services::TestingConfigService).to have_received(:new).once
    end
  end
end
