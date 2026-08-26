# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Communication::CommunicationMessage, type: :model do
  include CommunicationHelper
  include CommunicationChannelHelper

  let(:communication) { create_communication(account) }

  describe 'associations' do
    it { is_expected.to belong_to(:workspace) }
    it { is_expected.to belong_to(:ticket) }
    it { is_expected.to belong_to(:account) }
    it { is_expected.to have_many(:communication_channels) }
    it { is_expected.to have_many(:attachments) }
  end

  describe 'validations' do
    it { is_expected.to validate_presence_of(:object_id) }
    it { is_expected.to validate_presence_of(:object_type) }
    it { is_expected.to validate_presence_of(:sender_id) }
    it {
      expect(described_class.new).to define_enum_for(:object_type)
        .with_values(tickets: 1)
    }
  end

  describe 'methods' do
    describe '#s3_msg_path' do
      it 'returns the S3 message path' do
        expect(communication.s3_msg_path).to eq("#{account.id}/#{communication.workspace_id}/#{communication.object_type}/#{communication.object_id}/comm/#{communication.id}/msg.json")
      end
    end

    describe '#s3_message_content' do
      before do
        allow(CloudAdapter::Storage).to receive(:read).and_return('{"msg":"This is a test message"}')
        communication.instance_variable_set(:@message, nil) # to remove memoization
      end

      it 'reads the message content from S3' do
        expect(CloudAdapter::Storage).to receive(:read).with(communication.s3_msg_path, S3_CONFIG[:communications_bucket])
        communication.message
      end

      it 'returns the message content' do
        expect(communication.message).to eq('This is a test message')
      end
    end

    describe 'messagable' do
      it 'returns the associated ticket' do
        ticket = account.tickets.last
        communication = create_communication(account, object_id: ticket.display_id)
        expect(communication.messagable).to eq(ticket)
      end
    end

  end
end
