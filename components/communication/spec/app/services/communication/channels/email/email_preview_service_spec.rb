# frozen_string_literal: true

require_relative '../../../../../spec_helper'

RSpec.describe Communication::Channels::Email::EmailPreviewService, type: :service do
  include CommunicationHelper
  include CommunicationChannelHelper

  let(:object_record) { account.tickets.first }
  let(:sender) { account.users.first }
  let(:params) { communication_params(object_record, sender) }

  describe '#validate' do
    context 'when validation fails' do
      it 'returns an error response' do
        params[:sender_id] = 'invalid-type'
        response = described_class.new(params: params).validate
        expect(response.success).to be_falsey
        expect(response.item.errors).to be_present
        expect(response.item.errors).to be_of_kind(:sender_id, :datatype_mismatch)
      end
    end

    context 'when validation passes' do
      before {   allow_any_instance_of(Communication::CommunicationValidation).to receive(:valid?).and_return(true) }
      context 'when object record is not found' do
        it 'returns an error response' do
          params[:object_id] = Faker::Number.number(digits: 5).to_i
          response = described_class.new(params: params).validate
          expect(response.success).to be_falsey
          expect(response.item.errors).to be_present
          expect(response.item.errors[:object_record]).to include("ticket with id #{params[:object_id]} not found")
        end
      end

      context 'when communication is valid' do
        before do
          allow_any_instance_of(Communication::CommunicationMessage).to receive(:valid?).and_return(true)
        end

        it 'returns a success response' do
          response = described_class.new(params: params).validate
          expect(response.success).to be_truthy
          expect(response.item[:communications][:id]).to eq(nil)
        end

        it 'prepends preview prefix to subject' do
          response = described_class.new(params: params).validate
          expect(response.success).to be_truthy
          expect(response.item[:communications][:subject]).to eq("Email Preview: #{params[:subject]}")
        end
      end

      context 'when communication is invalid' do
        before do
          allow_any_instance_of(Communication::CommunicationMessage).to receive(:valid?).and_return(false)
        end

        it 'returns a failure response' do
          response = described_class.new(params: params).validate
          expect(response.success).to be_falsey
          expect(response.item.persisted?).to be_falsey
        end
      end
    end

    describe '#call' do
      context 'when communication is valid' do
        before do
          allow_any_instance_of(Communication::CommunicationMessage).to receive(:valid?).and_return(true)
          allow_any_instance_of(Communication::Channels::Email::EmailDeliveryService).to receive(:send_preview).and_return(true)
        end

        it 'sends an email preview' do
          expect_any_instance_of(Communication::Channels::Email::EmailDeliveryService).to receive(:send_preview)
          described_class.new(params: params).call
        end
      end
    end
  end
end
