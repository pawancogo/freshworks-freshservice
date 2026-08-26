# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Communication::CommunicationChannel, type: :model do
  include CommunicationHelper
  include CommunicationChannelHelper

  describe 'associations' do
    it { is_expected.to belong_to(:account) }
    it { is_expected.to belong_to(:communication) }
  end

  describe 'validations' do
    it {
      expect(described_class.new).to define_enum_for(:channel_type)
        .with_values(email: 1, zoom: 2)
    }
  end

  describe 'serialization' do
    it 'serializes notifiers as JSON' do
      communication = create_communication(account)
      notifiers = { email: 'example@example.com', id: Faker::Number.number(digits: 8), type: 'agent' }

      communication_channel = create_communication_channel(account, communication, notifiers: notifiers)

      expect(communication_channel.notifiers.to_json).to eq(notifiers.to_json)
    end
  end
end
