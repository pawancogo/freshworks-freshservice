# frozen_string_literal: true

require 'spec_helper'

describe Integrations::ZoomDeregisterWorker do
  it { is_expected.to be_processed_in :freshchannel_config }
  it { is_expected.to be_retryable 1 }

  context 'with channel_id in args' do
    it 'sends deregister request to channels' do
      allow_any_instance_of(IntegrationServices::Services::Freshchannel::ChannelDeregisterer).to receive(:call).and_return(true)
      channel_id = Faker::Lorem.characters(number: 10)
      Sidekiq::Testing.inline! do
        expect { described_class.perform_async({ channel_id: channel_id }) }.not_to raise_error
      end
    end
  end
end
