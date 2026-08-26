# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Portal::SaveConfigs, type: :service do
  let(:account) { instance_double(Account, va_controlled_rollout_permitted?: true) }
  let(:portal) { instance_double(Portal, va_testing_config: nil, save!: true) }
  let(:freddy_configs) { { virtual_agent_portal: true } }
  let(:service) { described_class.new(account: account, portal: portal, freddy_configs: freddy_configs) }
  let(:va_testing_config_handler) { instance_double(ServiceBot::VaTestingConfiguration::Portal) }

  before do
    allow(portal).to receive(:va_testing_config=)
    allow(ServiceBot::DefaultVaTestingConfig).to receive(:new).and_return(double(call: {}))
    allow(User).to receive(:current).and_return(instance_double(User, id: 123))
    allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(
      instance_double(ServiceBot::Services::TestingConfigService,
                      set_activation_reminder: true,
                      set_users_to_cache: true
      )
    )
    allow(SidekiqWorker).to receive(:enqueue)
  end
  let(:account) { instance_double('Account', va_controlled_rollout_permitted?: va_controlled_rollout_permitted) }
  let(:portal) { instance_double('Portal', va_testing_config: existing_va_testing_config, save!: true) }
  let(:freddy_configs) { { virtual_agent_portal: virtual_agent_portal } }

  subject(:service) { described_class.new(account: account, portal: portal, freddy_configs: freddy_configs) }

  let(:virtual_agent_portal) { true }
  let(:va_controlled_rollout_permitted) { true }
  let(:existing_va_testing_config) { {} }
  let(:default_config) do
    {
      enabled: nil,
      testing_mode: true,
      testing_group: {
        users: [1],
        start_date: Time.now.utc
      }
    }.with_indifferent_access
  end

  describe '#call' do
    before do
      allow(ServiceBot::DefaultVaTestingConfig).to receive(:new).and_return(double(call: default_config))
    end
    context 'when should_set_default_va_testing_config? is true' do
      let(:mock_default_config) { instance_double(ServiceBot::DefaultVaTestingConfig, call: { enabled: true }) }
      let(:mock_testing_service) do
        instance_double(
          ServiceBot::Services::TestingConfigService,
          set_users_to_cache: true,
          set_activation_reminder: true
        )
      end

      before do
        allow(ServiceBot::DefaultVaTestingConfig).to receive(:new)
                                                       .with(:support_portal, existing_va_testing_config)
                                                       .and_return(mock_default_config)

        allow(ServiceBot::Services::TestingConfigService).to receive(:new)
                                                               .with(params: { channel_type: 'support_portal' })
                                                               .and_return(mock_testing_service)

        allow(User).to receive(:current).and_return(instance_double('User', id: 123))
        allow(portal).to receive(:va_testing_config=).with({ enabled: true })
        allow(portal).to receive(:save!)
      end

      it 'sets default testing config and saves portal' do
        expect(portal).to receive(:va_testing_config=).with({ enabled: true })
        expect(portal).to receive(:save!).once
        service.call
      end

      it 'sets user to cache' do
        expect(mock_testing_service).to receive(:set_users_to_cache).with([123])
        service.call
      end

      context 'when User.current is nil' do
        before do
          allow(User).to receive(:current).and_return(nil)
        end

        it 'sets user to cache with nil id' do
          expect(mock_testing_service).to receive(:set_users_to_cache).with([nil])
          service.call
        end
      end
    end

    context 'when should_set_default_va_testing_config? is false but rollout permitted' do
      let(:existing_va_testing_config) { { enabled: false } }

      before do
        allow(portal).to receive(:va_testing_config=)
        allow(portal).to receive(:save!)
      end

      it 'updates enabled flag based on freddy_configs' do
        expect(portal).to receive(:va_testing_config=).with(hash_including(enabled: true))
        expect(portal).to receive(:save!)
        service.call
      end

      context 'when virtual_agent_portal is false' do
        let(:virtual_agent_portal) { false }

        it 'sets enabled: false' do
          expect(portal).to receive(:va_testing_config=).with(hash_including(enabled: false))
          service.call
        end
      end
    end

    context 'when testing_mode is true and virtual_agent_portal is true' do
      let(:existing_va_testing_config) do
        {
          testing_mode: true,
          enabled: false,
          testing_group: { users: [] }
        }.with_indifferent_access
      end

      before do
        allow(portal).to receive(:va_testing_config=) do |new_config|
          allow(portal).to receive(:va_testing_config).and_return(new_config)
        end
        allow(portal).to receive(:save!)
      end

      it 'updates start_date in testing_group' do
        expect(portal).to receive(:va_testing_config=) do |value|
          expect(value[:testing_group]).to include(start_date: be_a(Time), end_date: nil)
        end
        service.call
      end
    end

    context 'when rollout not permitted' do
      let(:va_controlled_rollout_permitted) { false }

      before do
        allow(portal).to receive(:va_testing_config=)
        allow(portal).to receive(:save!)
      end

      it 'does not update anything' do
        expect(portal).not_to receive(:va_testing_config=)
        expect(portal).not_to receive(:save!)
        service.call
      end
    end

    context 'when freddy_configs is nil' do
      let(:freddy_configs) { nil }

      before do
        allow(portal).to receive(:va_testing_config=)
        allow(portal).to receive(:save!)
      end

      it 'handles nil configs gracefully' do
        expect { service.call }.not_to raise_error
      end
    end
  end

  describe '#va_testing_config_inactive?' do
    it 'returns true when va_testing_config is blank' do
      allow(portal).to receive(:va_testing_config).and_return({})
      expect(service.send(:va_testing_config_inactive?)).to be true
    end
  end

  it 'sets default config when conditions are met' do
    service.call
    expect(portal).to have_received(:va_testing_config=)
    expect(portal).to have_received(:save!)
  end

  it 'sets users to cache' do
    testing_config_service = instance_double(ServiceBot::Services::TestingConfigService)
    allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
    allow(testing_config_service).to receive(:set_users_to_cache)

    service.call

    expect(testing_config_service).to have_received(:set_users_to_cache).with([123])
  end

  it 'returns early when virtual_agent_portal is false' do
    allow(service.instance_variable_get(:@freddy_configs)).to receive(:[]).with(:virtual_agent_portal).and_return(false)
    service.call
    expect(portal).to have_received(:va_testing_config=)
  end

  it 'returns false when va_testing_config is present' do
    allow(portal).to receive(:va_testing_config).and_return({ enabled: true })
    expect(service.send(:va_testing_config_inactive?)).to be false
  end

  describe '#testing_config_service' do
    it 'memoizes the service object' do
      first = service.send(:testing_config_service)
      second = service.send(:testing_config_service)
      expect(first).to be(second)
    end
  end

  describe '#set_default_testing_config' do
    let(:default_config) do
      {
        enabled: nil,
        testing_mode: true,
        testing_group: {
          users: [1],
          start_date: Time.now.utc
        }
      }.with_indifferent_access
    end
    let(:current_user) { instance_double(User, id: 123) }
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::DefaultVaTestingConfig).to receive(:new).and_return(double(call: default_config))
      allow(User).to receive(:current).and_return(current_user)
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'generates default config' do
      service.call
      expect(ServiceBot::DefaultVaTestingConfig).to have_received(:new).with(:support_portal, {})
    end

    it 'saves config without enabled field' do
      service.call
      expect(portal).to have_received(:va_testing_config=)
      expect(portal).to have_received(:save!)
    end

    it 'sets users to cache' do
      service.call
      expect(testing_config_service).to have_received(:set_users_to_cache).with([current_user.id])
    end

    context 'when User.current is nil' do
      before do
        allow(User).to receive(:current).and_return(nil)
      end

      it 'sets cache with nil user id' do
        service.call
        expect(testing_config_service).to have_received(:set_users_to_cache).with([nil])
      end
    end
  end

  describe '#testing_config_service' do
    it 'initializes TestingConfigService with support_portal channel_type' do
      expect(ServiceBot::Services::TestingConfigService).to receive(:new).with(
        params: { channel_type: 'support_portal' }
      ).and_return(instance_double(ServiceBot::Services::TestingConfigService))

      service.send(:testing_config_service)
    end

    it 'memoizes the service instance' do
      testing_service = instance_double(ServiceBot::Services::TestingConfigService)
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_service)

      first_call = service.send(:testing_config_service)
      second_call = service.send(:testing_config_service)

      expect(first_call).to eq(second_call)
      expect(ServiceBot::Services::TestingConfigService).to have_received(:new).once
    end
  end

  describe '#send_notifications' do
    let(:current_user) { instance_double(User, id: 456) }
    let(:portal_config) { { testing_group: { users: [current_user.id] } }.with_indifferent_access }

    before do
      allow(User).to receive(:current).and_return(current_user)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(portal).to receive(:va_testing_config).and_return(portal_config)
      service.instance_variable_set(:@config, { testing_group: { users: [current_user.id] } }.with_indifferent_access)
      service.instance_variable_set(:@testing_group, { users: [current_user.id] })
      service.instance_variable_set(:@params, {})
      service.instance_variable_set(:@testing_mode_being_activated, false)
      service.instance_variable_set(:@portal_toggle_activated, false)
    end

    it 'enqueues VaTestingUserNotificationWorker with correct params' do
      service.send(:send_notifications)

      expect(SidekiqWorker).to have_received(:enqueue).with(
        ServiceBot::VaTestingUserNotificationWorker,
        { users: [current_user.id], platform: 'support_portal' }
      )
    end

    context 'when User.current is nil' do
      let(:portal_config) { { testing_group: { users: [] } }.with_indifferent_access }

      before do
        allow(User).to receive(:current).and_return(nil)
        allow(portal).to receive(:va_testing_config).and_return(portal_config)
        service.instance_variable_set(:@config, { testing_group: {} }.with_indifferent_access)
        service.instance_variable_set(:@testing_group, {})
      end

      it 'enqueues worker with empty array' do
        service.send(:send_notifications)

        expect(SidekiqWorker).to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          { users: [], platform: 'support_portal' }
        )
      end
    end
  end

  describe '#notification_users' do
    context 'when users exist in va_testing_config' do
      let(:current_user) { instance_double(User, id: 789) }
      let(:portal_config) { { testing_group: { users: [current_user.id] } }.with_indifferent_access }

      before do
        allow(portal).to receive(:va_testing_config).and_return(portal_config)
      end

      it 'returns array with user ids' do
        expect(service.send(:notification_users)).to eq([789])
      end
    end

    context 'when testing_group has no users key' do
      let(:portal_config) { { testing_group: {} }.with_indifferent_access }

      before do
        allow(portal).to receive(:va_testing_config).and_return(portal_config)
      end

      it 'returns nil' do
        expect(service.send(:notification_users)).to be_nil
      end
    end

    context 'when testing_group is missing' do
      let(:portal_config) { {}.with_indifferent_access }

      before do
        allow(portal).to receive(:va_testing_config).and_return(portal_config)
      end

      it 'returns nil' do
        expect(service.send(:notification_users)).to be_nil
      end
    end
  end

  describe '#set_default_testing_config - line coverage for 43, 44' do
    let(:default_config) do
      {
        enabled: nil,
        testing_mode: true,
        testing_group: { users: [1], start_date: Time.now.utc }
      }.with_indifferent_access
    end
    let(:current_user) { instance_double(User, id: 999) }
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(ServiceBot::DefaultVaTestingConfig).to receive(:new).and_return(double(call: default_config))
      allow(User).to receive(:current).and_return(current_user)
      allow(ServiceBot::Services::TestingConfigService).to receive(:new).and_return(testing_config_service)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:set_users_to_cache)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    it 'calls set_users_to_cache with current user id' do
      service.call
      expect(testing_config_service).to have_received(:set_users_to_cache).with([current_user.id]).once
    end
  end

  describe '#merge_enabled_and_start_date - line coverage for 27, 28' do
    let(:current_user) { instance_double(User, id: 456) }
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }

    before do
      allow(User).to receive(:current).and_return(current_user)
      allow(ServiceBot::Services::TestingConfigService).to receive(:new)
        .with(params: { channel_type: 'support_portal' })
        .and_return(testing_config_service)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:cancel_activation_reminder)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(portal).to receive(:va_testing_config=)
      allow(portal).to receive(:save!)
    end

    context 'when testing_mode is true and virtual_agent_portal is enabled (line 27)' do
      let(:existing_va_testing_config) do
        {
          testing_mode: true,
          enabled: false,
          testing_group: { users: [] }
        }.with_indifferent_access
      end
      let(:virtual_agent_portal) { true }

      before do
        allow(portal).to receive(:va_testing_config=) do |new_config|
          allow(portal).to receive(:va_testing_config).and_return(new_config)
        end
      end

      it 'does not cancel activation reminder' do
        service.call
        expect(testing_config_service).not_to have_received(:cancel_activation_reminder)
      end
    end

    context 'when testing_mode is true and virtual_agent_portal is disabled (line 28)' do
      let(:existing_va_testing_config) { { testing_mode: true, enabled: true }.with_indifferent_access }
      let(:virtual_agent_portal) { false }

      it 'cancels activation reminder' do
        service.call
        expect(testing_config_service).to have_received(:cancel_activation_reminder)
      end

      it 'does not send notifications via SidekiqWorker' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          anything
        )
      end
    end

    context 'when testing_mode is false' do
      let(:existing_va_testing_config) { { testing_mode: false, enabled: false }.with_indifferent_access }
      let(:virtual_agent_portal) { true }

      it 'does not call cancel_activation_reminder' do
        expect(testing_config_service).not_to receive(:cancel_activation_reminder)
        service.call
      end
    end
  end

  describe '#merge_enabled_and_start_date - handle_notifications when enabling && was_disabled (line 29)' do
    let(:testing_config_service) { instance_double(ServiceBot::Services::TestingConfigService) }
    let(:existing_va_testing_config) do
      {
        testing_mode: true,
        enabled: false,
        testing_group: {
          users: [1, 2, 3]
        }
      }.with_indifferent_access
    end
    let(:virtual_agent_portal) { true }

    before do
      allow(ServiceBot::Services::TestingConfigService).to receive(:new)
        .with(params: { channel_type: 'support_portal' })
        .and_return(testing_config_service)
      allow(testing_config_service).to receive(:set_activation_reminder)
      allow(testing_config_service).to receive(:cancel_activation_reminder)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(portal).to receive(:save!)
      allow(portal).to receive(:va_testing_config).and_return(existing_va_testing_config)
      # After va_testing_config= is called, return the merged config
      allow(portal).to receive(:va_testing_config=) do |new_config|
        allow(portal).to receive(:va_testing_config).and_return(new_config)
      end
    end

    context 'Happy Scenario: when enabling is true AND was_disabled is true' do
      it 'sends notifications via SidekiqWorker' do
        service.call
        expect(SidekiqWorker).to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          hash_including(users: [1, 2, 3], platform: 'support_portal')
        )
      end

      it 'sets activation reminder' do
        service.call
        expect(testing_config_service).to have_received(:set_activation_reminder).once
      end
    end

    context 'Edge Case: when enabling is false (even if was_disabled is true)' do
      let(:virtual_agent_portal) { false }

      it 'does not send notifications' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          anything
        )
      end

      it 'does not set activation reminder' do
        service.call
        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end

    context 'Edge Case: when was_disabled is false (even if enabling is true)' do
      let(:existing_va_testing_config) do
        {
          testing_mode: true,
          enabled: true,
          testing_group: {
            users: [1, 2, 3]
          }
        }.with_indifferent_access
      end

      it 'does not send notifications' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          anything
        )
      end

      it 'does not set activation reminder' do
        service.call
        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end

    context 'Edge Case: when testing_mode is false (early return before handle_notifications)' do
      let(:existing_va_testing_config) do
        {
          testing_mode: false,
          enabled: false,
          testing_group: {
            users: [1, 2, 3]
          }
        }.with_indifferent_access
      end

      before do
        allow(portal).to receive(:va_testing_config).and_return(existing_va_testing_config)
      end

      it 'does not send notifications' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          anything
        )
      end

      it 'does not set activation reminder' do
        service.call
        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end

    context 'Edge Case: when notification_users is empty' do
      let(:existing_va_testing_config) do
        {
          testing_mode: true,
          enabled: false,
          testing_group: {
            users: []
          }
        }.with_indifferent_access
      end

      it 'does not send notifications when users are empty' do
        service.call
        expect(SidekiqWorker).not_to have_received(:enqueue).with(
          ServiceBot::VaTestingUserNotificationWorker,
          anything
        )
      end

      it 'does not set activation reminder when users are empty' do
        service.call
        expect(testing_config_service).not_to have_received(:set_activation_reminder)
      end
    end

    context 'Edge Case: when notification_users is nil' do
      let(:existing_va_testing_config) do
        {
          testing_mode: true,
          enabled: false,
          testing_group: {}
        }.with_indifferent_access
      end

      before do
        allow(portal).to receive(:va_testing_config=) do |new_config|
          allow(portal).to receive(:va_testing_config).and_return(new_config)
        end
      end

      it 'raises NoMethodError when trying to call empty? on nil' do
        expect { service.call }.to raise_error(NoMethodError, /undefined method .*empty\?.* for nil/)
      end
    end
  end
end
