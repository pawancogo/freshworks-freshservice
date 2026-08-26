# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Communication::Channels::BaseService, type: :service do
  include CommunicationHelper

  let(:communication) { create_communication(account) }
  let!(:communication_channels) { FactoryBot.create_list(:communication_channel, 5, communication: communication) }

  describe '#communication_channels' do
    it 'returns the communication channels' do
      expect(described_class.new(communication).communication_channels).to match_array(communication_channels)
    end
  end
end
