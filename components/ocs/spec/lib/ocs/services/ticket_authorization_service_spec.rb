# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Ocs::Services::TicketAuthorizationService, type: :service do
  include TicketHelper
  include UsersHelper

  let(:ticket_display_id) { ticket.display_id }
  let(:user) {  Account.current.agents.first.user }
  let(:ticket) { create_ticket }

  before do
    allow(User).to receive(:current).and_return(user)
  end

  describe '#call' do
    context 'when ticket_display_id is provided' do
      subject { described_class.new(ticket_display_id: ticket_display_id).call }

      context 'when the ticket exists' do
        context 'when the user has access to the ticket' do
          before do
            allow(user).to receive(:privilege?)
              .with(:notify_oncall_responders, ticket, options: { workspace_id: ticket.workspace_id })
              .and_return(true)
          end

          it 'returns the ticket display id' do
            expect(subject).to eq([ticket_display_id])
          end
        end

        context 'when the user does not have access to the ticket' do
          before do
            allow(user).to receive(:privilege?)
            .with(:notify_oncall_responders, ticket, options: { workspace_id: ticket.workspace_id })
            .and_return(false)
          end

          it 'returns an empty array' do
            expect(subject).to eq([])
          end
        end
      end

      context 'when the ticket does not exist' do
        it 'returns an empty array' do
          ticket.destroy
          expect(subject).to eq([])
        end
      end
    end

    context 'when ticket_display_id is not provided' do
      subject { described_class.new.call }

      it 'returns an empty array' do
        expect(subject).to eq([])
      end
    end
  end
end
