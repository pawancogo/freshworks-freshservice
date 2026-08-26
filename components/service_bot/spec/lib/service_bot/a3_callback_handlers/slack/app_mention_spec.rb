# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::AppMention, type: :unit do
  describe '#call' do
    it 'delegates to MessageReceived with the same params' do
      params = { intent: 'MESSAGE' }.with_indifferent_access
      handler = instance_double(ServiceBot::A3CallbackHandlers::Slack::MessageReceived, call: :done)

      expect(ServiceBot::A3CallbackHandlers::Slack::MessageReceived).to receive(:new)
        .with(params: params).and_return(handler)
      expect(handler).to receive(:call)

      expect(described_class.new(params: params).call).to eq(:done)
    end
  end
end
