# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::VaTestingConfiguration::Portal, type: :controller do
  let(:account) { Account.current }
  let(:portal) { account.main_portal_from_cache }
  let(:user) { create_dummy_customer }
  let(:platform) { 'support_portal' }

  before do
    account.make_current
  end

  describe '#initialize' do
    context 'when testing_mode transitions from false to true' do
      let(:config) { { enabled: true, testing_mode: false, testing_group: { users: [] } } }
      let(:params) { { enabled: true, testing_mode: true, testing_group: { users: [user.id] }, portal: portal } }

      it 'sets @testing_mode_being_activated to true' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.instance_variable_get(:@testing_mode_being_activated)).to be true
      end

      it 'sets @portal_toggle_activated to false' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.instance_variable_get(:@portal_toggle_activated)).to be false
      end
    end

    context 'when enabled transitions from false to true' do
      let(:config) { { enabled: false, testing_mode: true, testing_group: { users: [] } } }
      let(:params) { { enabled: true, testing_mode: true, testing_group: { users: [user.id] }, portal: portal } }

      it 'sets @portal_toggle_activated to true' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.instance_variable_get(:@portal_toggle_activated)).to be true
      end

      it 'sets @testing_mode_being_activated to false' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.instance_variable_get(:@testing_mode_being_activated)).to be false
      end
    end

    context 'when both testing_mode and enabled are already true' do
      let(:config) { { enabled: true, testing_mode: true, testing_group: { users: [] } } }
      let(:params) { { enabled: true, testing_mode: true, testing_group: { users: [user.id] }, portal: portal } }

      it 'sets @testing_mode_being_activated to false' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.instance_variable_get(:@testing_mode_being_activated)).to be false
      end

      it 'sets @portal_toggle_activated to false' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.instance_variable_get(:@portal_toggle_activated)).to be false
      end
    end

    context 'when both testing_mode and enabled transition from false to true' do
      let(:config) { { enabled: false, testing_mode: false, testing_group: { users: [] } } }
      let(:params) { { enabled: true, testing_mode: true, testing_group: { users: [user.id] }, portal: portal } }

      it 'sets @testing_mode_being_activated to true' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.instance_variable_get(:@testing_mode_being_activated)).to be true
      end

      it 'sets @portal_toggle_activated to true' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.instance_variable_get(:@portal_toggle_activated)).to be true
      end
    end
  end

  describe '#schedule_activation_reminder' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(testing_config_service).to receive(:disable_testing_mode)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when testing mode is newly enabled' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'calls set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end

    context 'when VA is newly enabled with testing mode already on' do
      let(:config) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'calls set_activation_reminder because portal toggle is being activated' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end

    context 'when both testing mode and VA are newly enabled' do
      let(:config) do
        {
          enabled: false,
          testing_mode: false,
          testing_group: { users: [] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'calls set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end

    context 'when testing mode is already enabled and VA is already enabled' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal
        }
      end

      it 'does not call set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end

    context 'when testing mode is disabled but VA is enabled' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [user.id] },
          portal: portal
        }
      end

      it 'does not call set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end
  end

  describe '#update_testing_group' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(testing_config_service).to receive(:disable_testing_mode)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when testing mode is enabled' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal
        }
      end

      it 'updates testing group and schedules reminder if needed' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_users_to_cache).with([user.id])
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          hash_including(users: [user.id], platform: 'support_portal')
        )
      end
    end

    context 'when testing mode is not enabled' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [user.id] },
          portal: portal
        }
      end

      it 'does not update testing group or schedule reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:set_users_to_cache)
        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end
  end

  describe '#testing_mode_being_activated?' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(testing_config_service).to receive(:disable_testing_mode)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when testing_mode transitions from false to true' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'schedules reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end

    context 'when testing_mode is already true but enabled transitions to true' do
      let(:config) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'schedules reminder because portal toggle is being activated' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end

    context 'when testing_mode remains false' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'does not schedule reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end
  end

  describe 'edge cases for testing_mode_being_activated?' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(testing_config_service).to receive(:disable_testing_mode)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when testing_mode changes from nil to true' do
      let(:config) do
        {
          enabled: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'schedules activation reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end

    context 'when enabled changes from nil to true with testing_mode true' do
      let(:config) do
        {
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'schedules activation reminder because portal toggle is being activated' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end
  end

  describe '#update_start_date?' do
    context 'when @testing_mode_being_activated is true' do
      let(:config) { { enabled: true, testing_mode: false, testing_group: { users: [] } } }
      let(:params) { { enabled: true, testing_mode: true, testing_group: { users: [user.id] }, portal: portal } }

      it 'returns true' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.update_start_date?).to be true
      end
    end

    context 'when enabled transitions from false to true' do
      let(:config) { { enabled: false, testing_mode: true, testing_group: { users: [] } } }
      let(:params) { { enabled: true, testing_mode: true, testing_group: { users: [user.id] }, portal: portal } }

      it 'returns true' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.update_start_date?).to be true
      end
    end

    context 'when neither testing_mode nor enabled is being activated' do
      let(:config) { { enabled: true, testing_mode: true, testing_group: { users: [] } } }
      let(:params) { { enabled: true, testing_mode: true, testing_group: { users: [user.id] }, portal: portal } }

      it 'returns false' do
        portal_config = described_class.new(platform, config, params)
        expect(portal_config.update_start_date?).to be false
      end
    end
  end

  describe '#cancel_activation_reminder when portal toggle is deactivated' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:cancel_activation_reminder)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(testing_config_service).to receive(:disable_testing_mode)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when portal is deactivated (enabled transitions from true to false)' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'calls cancel_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:cancel_activation_reminder)
      end

      it 'does not call set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end

    context 'when portal is deactivated with testing_mode false' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: false,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'calls cancel_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:cancel_activation_reminder)
      end
    end

    context 'when portal is not deactivated (enabled remains true)' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'does not call cancel_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:cancel_activation_reminder)
      end
    end

    context 'when portal is not deactivated (enabled transitions from false to true)' do
      let(:config) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'does not call cancel_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:cancel_activation_reminder)
      end
    end

    context 'when portal is not deactivated (enabled remains false)' do
      let(:config) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'does not call cancel_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:cancel_activation_reminder)
      end
    end
  end

  describe '#schedule_activation_reminder when first_time_activation? && !@portal_toggle_deactivated' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:cancel_activation_reminder)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(testing_config_service).to receive(:disable_testing_mode)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when first_time_activation? is true and portal is not deactivated' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'calls set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end

    context 'when first_time_activation? is true but portal is deactivated' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [] }
        }
      end

      let(:params) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'does not call set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end

    context 'when first_time_activation? is false and portal is not deactivated' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'does not call set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end

    context 'when portal toggle is activated (first_time_activation? true) and not deactivated' do
      let(:config) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal,
          workspace_id: portal.id
        }
      end

      it 'calls set_activation_reminder' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(testing_config_service).to have_received(:set_activation_reminder)
      end
    end
  end

  describe '#send_notifications when send_notification? && !@portal_toggle_deactivated' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:cancel_activation_reminder)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(testing_config_service).to receive(:disable_testing_mode)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    context 'when send_notification? is true and portal is not deactivated' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal
        }
      end

      it 'calls send_notifications' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(SidekiqWorker).to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          hash_including(users: [user.id], platform: 'support_portal')
        )
      end
    end

    context 'when send_notification? is true but portal is deactivated' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [] }
        }
      end

      let(:params) do
        {
          enabled: false,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal
        }
      end

      it 'does not call send_notifications' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(SidekiqWorker).not_to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          anything
        )
      end
    end

    context 'when send_notification? is false and portal is not deactivated' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal
        }
      end

      it 'does not call send_notifications' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(SidekiqWorker).not_to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          anything
        )
      end
    end

    context 'when first_time_activation? is true (send_notification? true) and portal is not deactivated' do
      let(:config) do
        {
          enabled: true,
          testing_mode: false,
          testing_group: { users: [] }
        }
      end

      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] },
          portal: portal
        }
      end

      it 'calls send_notifications' do
        portal_config = described_class.new(platform, config, params)
        portal_config.call

        expect(SidekiqWorker).to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          hash_including(users: [user.id], platform: 'support_portal')
        )
      end
    end

    context 'when new users are added (send_notification? true) and portal is not deactivated' do
      let(:config) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id] }
        }
      end

      let(:new_user) { create_dummy_customer }
      let(:params) do
        {
          enabled: true,
          testing_mode: true,
          testing_group: { users: [user.id, new_user.id] },
          portal: portal
        }
      end
    end
  end
end
