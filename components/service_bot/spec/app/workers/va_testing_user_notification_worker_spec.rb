# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::VaTestingUserNotificationWorker, type: :worker do
  let(:account) { Account.current }
  let(:user) { create_dummy_customer }

  before do
    account.make_current
  end

  describe '#perform' do
    context 'when channel_name is present' do
      let(:args) do
        {
          channel_name: 'test-channel',
          platform: 'slack',
          users: [user.id]
        }
      end

      it 'sends email via VaTestingChannelScopeNotifier' do
        notifier = instance_double(ServiceBot::VaTestingChannelScopeNotifier)
        allow(ServiceBot::VaTestingChannelScopeNotifier).to receive(:new).with(args).and_return(notifier)
        allow(notifier).to receive(:send_email)

        described_class.new.perform(args)

        expect(ServiceBot::VaTestingChannelScopeNotifier).to have_received(:new).with(args)
        expect(notifier).to have_received(:send_email)
      end
    end

    context 'when platform is support_portal' do
      let(:args) do
        {
          platform: 'support_portal',
          users: [user.id]
        }
      end

      it 'sends email via VaTestingPortalNotifier' do
        notifier = instance_double(ServiceBot::VaTestingPortalNotifier)
        allow(ServiceBot::VaTestingPortalNotifier).to receive(:new).with(args).and_return(notifier)
        allow(notifier).to receive(:send_email)

        described_class.new.perform(args)

        expect(ServiceBot::VaTestingPortalNotifier).to have_received(:new).with(args)
        expect(notifier).to have_received(:send_email)
      end
    end

    context 'when platform is not support_portal and channel_name is not present' do
      let(:args) do
        {
          platform: 'slack',
          users: [user.id]
        }
      end

      it 'sends email via VaTestingDmScopeNotifier' do
        notifier = instance_double(ServiceBot::VaTestingDmScopeNotifier)
        allow(ServiceBot::VaTestingDmScopeNotifier).to receive(:new).with(args).and_return(notifier)
        allow(notifier).to receive(:send_email)

        described_class.new.perform(args)

        expect(ServiceBot::VaTestingDmScopeNotifier).to have_received(:new).with(args)
        expect(notifier).to have_received(:send_email)
      end
    end
  end
end
