# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../../spec_helper'

RSpec.describe Communication::Channels::Email::EmailCommunicationService do
  include CommunicationHelper
  include CommunicationChannelHelper
  let(:object_record) { account.tickets.first }
  let(:sender) { account.users.first }
  let(:params) { communication_params(object_record, sender) }
  let(:item) { create_communication(account) }

  before do
    allow(Communication::CommunicationCreateService).to receive(:call).with(params: params).and_return( Communication::CommunicationResponse.new(true, item, false))
    allow_any_instance_of(Communication::EmailCommunicationDeliveryWorker).to receive(:enqueue).with(communication_id: item.id).and_return(true)
  end

  describe 'communication creation' do
    before { allow_any_instance_of(described_class).to receive(:private_api?).and_return(true) }

    it 'calls CommunicationCreateService with the given params' do
      expect(Communication::CommunicationCreateService).to receive(:call).with(params: params)
      described_class.new(params).call
    end

    it 'enqueues EmailCommunicationDeliveryWorker with the communication id' do
      expect_any_instance_of(described_class).to receive(:enqueue_email_delivery_worker).with(communication_id: item.id)
      described_class.new(params).call
    end

    it 'returns the result of CommunicationCreateService' do
      response = described_class.new(params).call
      expect(response.success).to eq(true)
      expect(response.item).to eq(Communication::CommunicationMessageBlueprint.render_as_hash(item, view: :email_show_or_create, root: :communications))
      expect(response.error_options_present).to eq(false)
    end

    context 'when private_api? is false' do
      before { allow_any_instance_of(described_class).to receive(:private_api?).and_return(false) }
      it 'returns the result of CommunicationCreateService' do
        response = described_class.new(params).call
        expect(response.success).to eq(true)
        expect(response.item).to eq(Communication::CommunicationMessageBlueprint.render_as_hash(item, view: :email_show_or_create_public, root: :communication, channel_type: 'email'))
        expect(response.error_options_present).to eq(false)
      end
    end
  end

  context 'when CommunicationCreateService is not successful' do
    before do
      allow(Communication::CommunicationCreateService).to receive(:call).and_return( Communication::CommunicationResponse.new(false, item, false))
    end

    it 'does not enqueue EmailCommunicationDeliveryWorker' do
      expect(described_class.new(params)).not_to receive(:enqueue_email_send_worker)
      described_class.new(params).call
    end

    it 'returns the result of CommunicationCreateService' do
      response = described_class.new(params).call
      expect(response.success).to eq(false)
      expect(response.item).to eq(item)
    end
  end
end
