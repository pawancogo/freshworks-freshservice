# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::TestingConfigService, type: :controller do
  include IntegrationsHelper
  let(:user1) { create_dummy_customer }
  let(:slack_service) { described_class.new(params: {channel_type: 'slack'}) }
  let(:gchat_service) { described_class.new(params: {channel_type: 'gchat'}) }
  let(:msteams_service) { described_class.new(params: {channel_type: 'ms_teams'}) }
  let(:zoom_service) { described_class.new(params: {channel_type: 'zoom'}) }

  before do
    account.reload
    account.make_current
    install_slack_app
    install_teams_app

  end

  def install_slack_app(options = {})
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    @account.installed_applications.with_name('service_bot_slack').destroy_all
    input_options = {
      'notifications' => {
        'ticket_status_change' => true,
        'ticket_reply' => true,
        'sr_approval' => true,
        'change_approval' => true
      },
      'virtual_agent' => true,
      'workspace_name' => 'test workspace',
      'testing_mode' => true,
      'testing_group' => {
        'channel_name' => 'test channel',
        'channel_id' => 123,
        'users' => [user1.id]
      }
    }
    create_installed_applications({ configs: input_options, account_id: @account.id, application_name: 'service_bot_slack' })
  end

  def install_teams_app(agent_updated: false)
    user1 = create_dummy_customer
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(true)
    allow_any_instance_of(Integrations::Msteams::BotMessenger).to receive(:push_auth_key_to_bot).and_return(true)
    @account.installed_applications.with_name('msteams').destroy_all
    input_options = {
      inputs: {
        'app_name' => 'msteams',
        'tenant_id' => 'abe92291-f109-4e88-9d54-2259bb87bd6c',
        :channel_id => 7_839_866_231_326_600_314,
        'version' => 'V2',
        'ml_suggestions' => true,
        'agent_updated' => agent_updated,
        'testing_mode' => true,
        'testing_group' => {
          'channel_name' => 'test channel',
          'team_name' => 'test team',
          'channel_id' => 123,
          'team_id' => 456,
          'users' => [user1.id]
        }
      }
    }
    create_installed_applications(
      { configs: input_options, account_id: @account.id, application_name: 'msteams' }
    )
  end

  describe '#testing_mode_enabled?' do
    context 'when channel_type is not Slack or MS Teams' do
      it 'returns false' do
        expect(zoom_service.testing_mode_enabled?).to eq(false)
      end

      it 'returns false for any unrecognized channel type' do
        unknown_service = described_class.new(params: {channel_type: 'unknown_platform'})
        expect(unknown_service.testing_mode_enabled?).to eq(false)
      end

      it 'returns false for empty channel type' do
        empty_service = described_class.new(params: {channel_type: ''})
        expect(empty_service.testing_mode_enabled?).to eq(false)
      end
    end

    context 'when Slack testing mode is enabled with virtual agent' do
      before do
        allow(@account).to receive_message_chain(:slack_app, :configs).and_return(
          { testing_mode: true, 'virtual_agent' => true }.with_indifferent_access
        )
      end

      it 'returns true' do
        expect(slack_service.send(:slack_testing_mode?)).to eq(true)
        expect(slack_service.testing_mode_enabled?).to eq(true)
      end
    end

    context 'when Slack testing mode is disabled' do
      before do
        allow(slack_service).to receive(:slack_app_configs).and_return(
          { testing_mode: false, 'virtual_agent' => true }.with_indifferent_access
        )
      end
      it 'returns false' do
        expect(slack_service.send(:slack_testing_mode?)).to eq(false)
        expect(slack_service.testing_mode_enabled?).to eq(false)
      end
    end

    context 'when Slack virtual agent is false' do
      before do
        allow(slack_service).to receive_message_chain(:slack_app_configs).and_return(
          { testing_mode: true, 'virtual_agent' => false }.with_indifferent_access
        )
      end
      it 'returns false' do
        expect(slack_service.send(:slack_testing_mode?)).to eq(false)
        expect(slack_service.testing_mode_enabled?).to eq(false)
      end
    end

    context 'when MS Teams testing mode is enabled with ml_suggestions' do
      before do
        allow(msteams_service).to receive_message_chain(:msteams_app_configs).and_return(
          { inputs: { testing_mode: true, 'ml_suggestions' => true } }.with_indifferent_access
        )
      end
      it 'returns true' do
        expect(msteams_service.send(:msteams_testing_mode?)).to eq(true)
        expect(msteams_service.testing_mode_enabled?).to eq(true)
      end
    end

    context 'when MS Teams testing mode is disabled' do
      before do
        allow(msteams_service).to receive_message_chain(:msteams_app_configs).and_return(
          { inputs: { testing_mode: false, 'ml_suggestions' => true } }.with_indifferent_access
        )
      end
      it 'returns false' do
        expect(msteams_service.send(:msteams_testing_mode?)).to eq(false)
        expect(msteams_service.testing_mode_enabled?).to eq(false)
      end
    end

    context 'when MS Teams ml_suggestions is false' do
      before do
        allow(msteams_service).to receive_message_chain(:msteams_app_configs).and_return(
          { inputs: { testing_mode: true, 'ml_suggestions' => false } }.with_indifferent_access
        )
      end
      it 'returns false' do
        expect(msteams_service.send(:msteams_testing_mode?)).to eq(false)
        expect(msteams_service.testing_mode_enabled?).to eq(false)
      end
    end

    context 'when GChat testing mode is enabled with virtual agent' do
      before do
        allow(gchat_service).to receive(:gchat_app_configs).and_return(
          { testing_mode: true, 'virtual_agent' => true }.with_indifferent_access
        )
      end

      it 'returns true' do
        expect(gchat_service.send(:gchat_testing_mode?)).to eq(true)
        expect(gchat_service.testing_mode_enabled?).to eq(true)
      end
    end

    context 'when GChat testing mode is disabled' do
      before do
        allow(gchat_service).to receive(:gchat_app_configs).and_return(
          { testing_mode: false, 'virtual_agent' => true }.with_indifferent_access
        )
      end

      it 'returns false' do
        expect(gchat_service.send(:gchat_testing_mode?)).to eq(false)
        expect(gchat_service.testing_mode_enabled?).to eq(false)
      end
    end

    context 'when GChat virtual agent is false' do
      before do
        allow(gchat_service).to receive(:gchat_app_configs).and_return(
          { testing_mode: true, 'virtual_agent' => false }.with_indifferent_access
        )
      end

      it 'returns false' do
        expect(gchat_service.send(:gchat_testing_mode?)).to eq(false)
        expect(gchat_service.testing_mode_enabled?).to eq(false)
      end
    end

    context 'when channel_type is SUPPORT_PORTAL' do
      let(:portal) { account.main_portal_from_cache }

      context 'when support_portal_testing_mode? returns true' do
        let(:portal_service) { described_class.new(params: {channel_type: 'support_portal'}) }
        before do
          allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?).and_return(true)
          portal.make_current
          allow(portal_service).to receive(:support_portal_configs).and_return({ enabled: true, testing_mode: true }.with_indifferent_access)
        end

        it 'calls support_portal_testing_mode? and returns true' do
          expect(portal_service).to receive(:support_portal_testing_mode?).and_call_original
          expect(portal_service.testing_mode_enabled?).to eq(true)
        end

        it 'verifies the SUPPORT_PORTAL case branch is executed' do
          expect(portal_service.send(:support_portal_testing_mode?)).to eq(true)
          expect(portal_service.testing_mode_enabled?).to eq(true)
        end
      end

      context 'when support_portal_testing_mode? returns false' do
        let(:portal_service) { described_class.new(params: {channel_type: 'support_portal'}) }

        before do
          allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?).and_return(true)
          portal.make_current
          allow(portal_service).to receive(:support_portal_configs).and_return({ enabled: true, testing_mode: false }.with_indifferent_access)
        end

        it 'calls support_portal_testing_mode? and returns false' do
          expect(portal_service).to receive(:support_portal_testing_mode?).and_call_original
          expect(portal_service.testing_mode_enabled?).to eq(false)
        end
      end
    end
  end

  describe '#user_in_testing_group?' do
    context 'when user is in the testing group' do
      it 'returns true' do
        allow(BaseRedis).to receive(:sismember?).and_return(true)
        expect(slack_service.user_in_testing_group?(user1.id)).to eq(true)
      end
    end

    context 'when user is not in the testing group' do
      it 'returns false' do
        allow(BaseRedis).to receive(:sismember?).and_return(false)
        expect(slack_service.user_in_testing_group?(user1.id)).to eq(false)
      end
    end
  end

  describe '#channel_in_testing_group?' do
    let(:channel_id) { 123 }

    context 'when channel is in the testing group' do
      it 'returns true' do
        allow(BaseRedis).to receive(:get_key).and_return(channel_id.to_s)
        expect(slack_service.channel_in_testing_group?(channel_id)).to eq(true)
      end
    end

    context 'when channel is not in the testing group' do
      it 'returns false' do
        allow(BaseRedis).to receive(:get_key).and_return('999')
        expect(slack_service.channel_in_testing_group?(channel_id)).to eq(false)
      end
    end
  end

  describe '#set_users_to_cache' do
    let(:user_ids) { [user1.id] }

    it 'adds users to the Redis cache' do
      expect(BaseRedis).to receive(:del).with(instance_of(String))
      expect(BaseRedis).to receive(:sadd).with(instance_of(String), user_ids)

      slack_service.set_users_to_cache(user_ids)
    end
  end

  describe '#set_channel_to_cache' do
    let(:channel_id) { 123 }

    it 'sets the channel in Redis cache' do
      expect(BaseRedis).to receive(:set_key).with(instance_of(String), channel_id)
      slack_service.set_channel_to_cache(channel_id)
    end
  end

  describe '#disable_testing_mode for slack' do
    before do
      allow(slack_service).to receive(:clear_cache)
      allow(slack_service).to receive(:cancel_activation_reminder)
    end

    it 'calls clear_cache, cancel_activation_reminder' do
      slack_service.disable_testing_mode
      expect(slack_service).to have_received(:clear_cache).once
      expect(slack_service).to have_received(:cancel_activation_reminder).once
    end
  end

  describe '#disable_testing_mode for teams' do
    before do
      allow(msteams_service).to receive(:clear_cache)
      allow(msteams_service).to receive(:cancel_activation_reminder)
    end

    it 'calls clear_cache, cancel_activation_reminder' do
      msteams_service.disable_testing_mode
      expect(msteams_service).to have_received(:clear_cache).once
      expect(msteams_service).to have_received(:cancel_activation_reminder).once
    end
  end

  describe '#workspace_name' do
    context 'when channel type is unsupported' do
      it 'returns nil' do
        expect(zoom_service.send(:workspace_name)).to be_nil
      end
    end
    context 'when Slack is used' do
      it 'returns the workspace name' do
        expect(slack_service.send(:workspace_name)).to eq('test workspace')
      end
    end

    context 'when GChat is used' do
      it 'returns the space_name from gchat_app_configs' do
        allow(gchat_service).to receive(:gchat_app_configs).and_return(
          { space_name: 'IT Support Space' }.with_indifferent_access
        )
        expect(gchat_service.send(:workspace_name)).to eq('IT Support Space')
      end

      it 'returns nil when space_name is absent' do
        allow(gchat_service).to receive(:gchat_app_configs).and_return(
          {}.with_indifferent_access
        )
        expect(gchat_service.send(:workspace_name)).to be_nil
      end
    end

    context 'when MS Teams is used' do
      it 'returns default' do
        expect(msteams_service.send(:workspace_name)).to eq('default')
      end
    end
  end

  describe 'GCHAT constant' do
    it 'equals gchat' do
      expect(described_class::GCHAT).to eq('gchat')
    end
  end

  describe '#gchat_app_configs (private)' do
    it 'returns configs from CurrentSpace' do
      mock_configs = { testing_mode: true, 'virtual_agent' => true, space_name: 'Test Space' }.with_indifferent_access
      allow_any_instance_of(ServiceBot::Gchat::CurrentSpace).to receive(:configs).and_return(mock_configs)
      expect(gchat_service.send(:gchat_app_configs)).to eq(mock_configs)
    end

    it 'is memoized' do
      mock_configs = { testing_mode: true }.with_indifferent_access
      allow_any_instance_of(ServiceBot::Gchat::CurrentSpace).to receive(:configs).and_return(mock_configs)
      first = gchat_service.send(:gchat_app_configs)
      second = gchat_service.send(:gchat_app_configs)
      expect(first).to equal(second)
    end
  end

  describe '#msteams_app_configs' do
    it 'returns the configs with indifferent access' do
      configs_result = msteams_service.send(:msteams_app_configs)
      expect(configs_result[:inputs][:ml_suggestions]).to eq(true)
      expect(configs_result['inputs']['ml_suggestions']).to eq(true)
    end
  end

  describe 'support_portal #current_portal' do
    let(:main_portal) { account.main_portal_from_cache }
    let(:portal_service) do
      described_class.new(params: { channel_type: 'support_portal' })
    end

    context 'when Portal.current is set' do
      before do
        main_portal.make_current
      end

      it 'returns Portal.current' do
        portal = portal_service.send(:current_portal)
        expect(portal.id).to eq(main_portal.id)
      end
    end

    context 'when Portal.current is nil' do
      before do
        allow(::Portal).to receive(:current).and_return(nil)
      end

      it 'falls back to main_portal_from_cache' do
        portal = portal_service.send(:current_portal)
        expect(portal.id).to eq(main_portal.id)
      end
    end
  end

  describe '#support_portal_configs' do
    let(:portal_service) { described_class.new(params: {channel_type: 'support_portal'}) }
    let(:portal) { account.main_portal_from_cache }

    context 'when portal has VA testing config' do
      before do
        allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?).and_return(true)
        allow(portal_service).to receive(:current_portal).and_return(portal)
        allow(portal).to receive(:va_testing_config).and_return({ 'testing_mode' => true })
      end

      it 'returns va_testing_config from current_portal' do
        configs = portal_service.send(:support_portal_configs)
        expect(configs).to eq({ 'testing_mode' => true })
      end
    end

    context 'when portal does not have VA config' do
      before do
        allow(FreddyConfigs).to receive(:virtual_agent_portal_enabled?).and_return(false)
        allow(portal_service).to receive(:current_portal).and_return(portal)
        allow(portal).to receive(:va_testing_config).and_return({})
      end

      it 'returns empty hash when va_testing_config is empty' do
        configs = portal_service.send(:support_portal_configs)
        expect(configs).to eq({})
      end
    end
  end

  describe '#cancellation_id' do
    context 'when channel_type is support_portal' do
      let(:portal_service) { described_class.new(params: {channel_type: 'support_portal'}) }

      it 'returns cancellation id with account_id at the end' do
        expected_id = "support_portal-*-#{account.id}"
        expect(portal_service.send(:cancellation_id)).to eq(expected_id)
      end
    end

    context 'when channel_type is slack' do
      it 'returns cancellation id without channel_type suffix' do
        expected_id = "#{account.id}-*"
        expect(slack_service.send(:cancellation_id)).to eq(expected_id)
      end
    end

    context 'when channel_type is ms_teams' do
      it 'returns cancellation id without channel_type suffix' do
        expected_id = "#{account.id}-*"
        expect(msteams_service.send(:cancellation_id)).to eq(expected_id)
      end
    end
  end

  describe '#remainder_id' do
    let(:reminder_count) { 1 }

    context 'when channel_type is support_portal' do
      let(:portal_service) { described_class.new(params: {channel_type: 'support_portal'}) }

      it 'returns remainder id with account_id at the end' do
        expected_id = "support_portal-#{reminder_count}-#{account.id}"
        expect(portal_service.send(:remainder_id, reminder_count)).to eq(expected_id)
      end

      it 'returns remainder id with different reminder_count' do
        reminder_count = 2
        expected_id = "support_portal-#{reminder_count}-#{account.id}"
        expect(portal_service.send(:remainder_id, reminder_count)).to eq(expected_id)
      end
    end

    context 'when channel_type is slack' do
      it 'returns remainder id without channel_type suffix' do
        expected_id = "#{account.id}-#{reminder_count}"
        expect(slack_service.send(:remainder_id, reminder_count)).to eq(expected_id)
      end

      it 'returns remainder id with different reminder_count' do
        reminder_count = 3
        expected_id = "#{account.id}-#{reminder_count}"
        expect(slack_service.send(:remainder_id, reminder_count)).to eq(expected_id)
      end
    end

    context 'when channel_type is ms_teams' do
      it 'returns remainder id without channel_type suffix' do
        expected_id = "#{account.id}-#{reminder_count}"
        expect(msteams_service.send(:remainder_id, reminder_count)).to eq(expected_id)
      end
    end
  end

  describe '#set_activation_reminder' do
    context 'for support_portal' do
      let(:portal_service) { described_class.new(params: {channel_type: 'support_portal'}) }
      let(:reminder_count) { 1 }

      it 'enqueues KairosScheduler with correct remainder_id' do
        expected_id = "support_portal-#{reminder_count}-#{account.id}"
        expect(SidekiqWorker).to receive(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(id: expected_id)
        )
        portal_service.set_activation_reminder(reminder_count)
      end
    end

    context 'for slack' do
      let(:reminder_count) { 1 }

      it 'enqueues KairosScheduler with correct remainder_id' do
        expected_id = "#{account.id}-#{reminder_count}"
        expect(SidekiqWorker).to receive(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(id: expected_id)
        )
        slack_service.set_activation_reminder(reminder_count)
      end
    end

    context 'for ms_teams' do
      let(:reminder_count) { 2 }

      it 'enqueues KairosScheduler with correct remainder_id' do
        expected_id = "#{account.id}-#{reminder_count}"
        expect(SidekiqWorker).to receive(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(id: expected_id)
        )
        msteams_service.set_activation_reminder(reminder_count)
      end
    end
  end

  describe '#cancel_activation_reminder' do
    context 'for support_portal' do
      let(:portal_service) { described_class.new(params: {channel_type: 'support_portal'}) }

      it 'calls KairosScheduler deque_job with correct cancellation_id' do
        expected_id = "support_portal-*-#{account.id}"
        expect(SidekiqWorker).to receive(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(
            method: "deque_job",
            id: expected_id
          )
        )
        portal_service.send(:cancel_activation_reminder)
      end
    end

    context 'for slack' do
      it 'calls KairosScheduler deque_job with correct cancellation_id' do
        expected_id = "#{account.id}-*"
        expect(SidekiqWorker).to receive(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(
            method: "deque_job",
            id: expected_id
          )
        )
        slack_service.send(:cancel_activation_reminder)
      end
    end

    context 'for ms_teams' do
      it 'calls KairosScheduler deque_job with correct cancellation_id' do
        expected_id = "#{account.id}-*"
        expect(SidekiqWorker).to receive(:enqueue).with(
          Scheduler::KairosScheduler,
          hash_including(
            method: "deque_job",
            id: expected_id
          )
        )
        msteams_service.send(:cancel_activation_reminder)
      end
    end
  end

  describe '#va_org_wide_enablement_email' do
    context 'for slack' do
      it 'enqueues VaEnabledNotificationWorker with platform' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::VaEnabledNotificationWorker,
          { platform: 'slack' }
        )
        slack_service.send(:va_org_wide_enablement_email)
      end
    end

    context 'for ms_teams' do
      it 'enqueues VaEnabledNotificationWorker with platform' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::VaEnabledNotificationWorker,
          { platform: 'ms_teams' }
        )
        msteams_service.send(:va_org_wide_enablement_email)
      end
    end

    context 'for support_portal' do
      let(:portal_service) { described_class.new(params: { channel_type: 'support_portal' }) }

      it 'enqueues VaEnabledNotificationWorker with platform' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::VaEnabledNotificationWorker,
          { platform: 'support_portal' }
        )
        portal_service.send(:va_org_wide_enablement_email)
      end
    end
  end
end
