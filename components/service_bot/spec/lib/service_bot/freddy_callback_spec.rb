# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallback do
  describe '#channel_type' do
    it 'returns the channel type from params' do
      params = {channel_context: { channel_type: 'SLACK' } }
      expect(ServiceBot::FreddyCallback.channel_type(params)).to eq('slack')
    end
  end
end
