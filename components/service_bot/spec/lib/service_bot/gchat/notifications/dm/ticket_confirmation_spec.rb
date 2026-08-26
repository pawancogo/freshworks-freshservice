# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::Dm::TicketConfirmation, type: :unit do
  include TicketHelper

  before do
    @account.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
    @requester.make_current
  end

  let(:ticket) { create_ticket({ status: 2, requester_id: @requester.id }) }
  let(:params) { { object_id: ticket.id, options: {} } }
  let(:service) { described_class.new(params: params) }

  describe '#initialize' do
    it 'stores the params' do
      expect(service.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call' do
    it 'delegates to ServiceBot::Gchat::ConfirmationMessage with correct payload' do
      confirmation_double = double(call: true)
      expect(ServiceBot::Gchat::ConfirmationMessage).to receive(:new).with(
        payload: { ticket_id: ticket.id, user_email: @requester.email }
      ).and_return(confirmation_double)

      service.call
    end

    it 'returns the result of ConfirmationMessage#call' do
      allow(ServiceBot::Gchat::ConfirmationMessage).to receive(:new).and_return(double(call: :sent))
      expect(service.call).to eq(:sent)
    end
  end

  describe '#confirmation_payload_dm (private)' do
    it 'returns ticket_id from params[:object_id] and user_email from User.current' do
      payload = service.send(:confirmation_payload_dm)
      expect(payload).to eq(ticket_id: ticket.id, user_email: @requester.email)
    end

    context 'when object_id is nil' do
      let(:params) { { object_id: nil } }

      it 'returns nil ticket_id' do
        payload = service.send(:confirmation_payload_dm)
        expect(payload[:ticket_id]).to be_nil
        expect(payload[:user_email]).to eq(@requester.email)
      end
    end
  end
end
