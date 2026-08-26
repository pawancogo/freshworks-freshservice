# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Slack::ChannelName do
  let(:channel_name) { described_class.new(params: { group_id: '12345' }) }
  before { @agent.make_current }
  describe '#call' do
    context 'when API returns a channel matching the group_id' do
      it 'returns the channel name' do
        slack_channels = [{ 'id' => '12345', 'realm_channel_name' => 'sample channel name' }]
        allow_any_instance_of(ServiceBot::Actions::SlackGroups).to receive(:call).and_return(slack_channels)
        expect(channel_name.call).to eq('sample channel name')
      end
    end

    context 'when API does not return a channel matching the group_id' do
      it 'returns nil' do
        slack_channels = [{ 'id' => '1234512345', 'realm_channel_name' => 'channel_name' }]
        allow_any_instance_of(ServiceBot::Actions::SlackGroups).to receive(:call).and_return(slack_channels)
        expect(channel_name.call).to eq(nil)
      end
    end

    context 'when an error occurs' do
      it 'logs the error and returns nil' do
        expect(Rails.logger).to receive(:error)
        allow_any_instance_of(ServiceBot::Actions::SlackGroups).to receive(:call).and_raise(StandardError)
        expect(channel_name.call).to eq('')
      end
    end

    context 'when API returns nil' do
      it 'returns nil' do
        allow_any_instance_of(ServiceBot::Actions::SlackGroups).to receive(:call).and_return(nil)
        expect(channel_name.call).to eq(nil)
      end
    end
  end
end
