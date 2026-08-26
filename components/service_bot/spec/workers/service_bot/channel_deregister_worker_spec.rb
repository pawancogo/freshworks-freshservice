# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ChannelDeregisterWorker, type: :worker do
  before do
    allow(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:new).and_return(double(call: true))
  end

  describe '#perform' do
    context 'when channel is slack' do
      it 'calls ChannelDeregisterer with slack token and resolves channel_id from inputs' do
        args = { configs: { 'inputs' => { 'channel_id' => 123_455 } }, channel: :slack }
        expect(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:new).with(
          channel_id: 123_455,
          host: SERVICE_BOT_CONFIG[:freshchannel][:host],
          token: SERVICE_BOT_CONFIG[:slack][:authorization]
        ).and_return(double(call: true))
        expect(IntegrationServices::Services::Freddy::Updater).not_to receive(:new)

        described_class.new.perform(args)
      end

      it 'accepts channel_id at top level' do
        args = { configs: { 'channel_id' => 99 }, channel: 'slack' }
        expect(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:new).with(
          channel_id: 99,
          host: SERVICE_BOT_CONFIG[:freshchannel][:host],
          token: SERVICE_BOT_CONFIG[:slack][:authorization]
        ).and_return(double(call: true))

        described_class.new.perform(args)
      end
    end

    context 'when channel is gchat' do
      it 'calls ChannelDeregisterer with gchat token and Freddy uninstall' do
        args = {
          configs: { 'channel_id' => 'spaces/AAA' },
          channel: :gchat,
          application_name: 'service_bot_gchat'
        }
        expect(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:new).with(
          channel_id: 'spaces/AAA',
          host: SERVICE_BOT_CONFIG[:freshchannel][:host],
          token: SERVICE_BOT_CONFIG[:gchat][:authorization]
        ).and_return(double(call: true))
        expect(IntegrationServices::Services::Freddy::Updater).to receive(:new).with(
          action: :uninstall,
          application_name: 'service_bot_gchat'
        ).and_return(double(call: true))

        described_class.new.perform(args)
      end

      it 'handles nil configs gracefully' do
        args = {
          configs: nil,
          channel: :gchat,
          application_name: 'service_bot_gchat'
        }
        expect(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:new).with(
          channel_id: nil,
          host: SERVICE_BOT_CONFIG[:freshchannel][:host],
          token: SERVICE_BOT_CONFIG[:gchat][:authorization]
        ).and_return(double(call: true))
        allow(IntegrationServices::Services::Freddy::Updater).to receive(:new).and_return(double(call: true))

        described_class.new.perform(args)
      end

      it 'rescues and logs when Freddy uninstall raises' do
        args = {
          configs: { 'channel_id' => 'spaces/AAA' },
          channel: :gchat,
          application_name: 'service_bot_gchat'
        }
        updater = double('Freddy::Updater')
        allow(updater).to receive(:call).and_raise(StandardError.new('freddy down'))
        allow(IntegrationServices::Services::Freddy::Updater).to receive(:new).with(
          action: :uninstall,
          application_name: 'service_bot_gchat'
        ).and_return(updater)
        expect(Rails.logger).to receive(:error).with(/Freddy uninstall failed/)
        expect(NewRelic::Agent).to receive(:notice_error)

        described_class.new.perform(args)
      end
    end
  end
end
