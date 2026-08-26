# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::ConfirmationMessage, type: :unit do
  include TicketHelper

  before do
    @account.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
  end

  let(:ticket) { create_ticket({ status: 2, requester_id: @requester.id, responder_id: @agent.id }) }
  let(:payload) { { ticket_id: ticket.id, user_email: @requester.email } }
  let(:service) { described_class.new(payload: payload) }

  before do
    allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
  end

  describe '#call' do
    it 'sets the current user and posts confirmation message' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
      service.call
      expect(User.current).to eq(@requester)
    end

    it 'posts DM confirmation with GCHAT card and reference_id' do
      allow(ServiceBot).to receive(:thread_unique_ref_id).with(
        ticket.requester_id, ticket.display_id, 'ticket', 'dm'
      ).and_return('unique-ref')

      captured = nil
      allow(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload]
        double(call: true)
      end

      service.call

      expect(captured[:reference_id]).to eq('unique-ref')
      expect(captured.dig(:body, 'GCHAT', 'cards')).to be_present
      expect(captured[:user_email]).to eq(@requester.email)
    end
  end

  describe '#dm_confirmation_payload (private)' do
    it 'builds payload via MessagePayloadFactory with gchat_ticket_confirmation_thread template' do
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: { body: {} })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(template: :gchat_ticket_confirmation_thread)
      ).and_return(factory)

      service.send(:set_current_user)
      service.send(:dm_confirmation_payload)
    end
  end

  describe '#notify_params (private)' do
    before { @requester.make_current }

    it 'includes ticket_link, human_display_id, subject, status, assigned_to, and created_on' do
      result = service.send(:notify_params)
      expect(result).to have_key(:ticket_link)
      expect(result).to have_key(:human_display_id)
      expect(result).to have_key(:subject)
      expect(result).to have_key(:status)
      expect(result).to have_key(:assigned_to)
      expect(result).to have_key(:created_on)
    end

    it 'sets assigned_to from ticket responder name' do
      result = service.send(:notify_params)
      expect(result[:assigned_to]).to eq(@agent.name)
    end

    it 'sets assigned_to to nil when ticket has no responder' do
      ticket_no_responder = create_ticket({ status: 2, requester_id: @requester.id })
      svc = described_class.new(payload: { ticket_id: ticket_no_responder.id, user_email: @requester.email })
      result = svc.send(:notify_params)
      expect(result[:assigned_to]).to be_nil
    end

    it 'formats created_on from ticket.created_at' do
      result = service.send(:notify_params)
      expect(result[:created_on]).to be_a(String)
      expect(result[:created_on]).to include('at')
    end
  end

  describe '#dm_context (private)' do
    before { @requester.make_current }

    it 'returns user_email, channel_type GCHAT, and reference_id' do
      ctx = service.send(:dm_context)
      expect(ctx[:user_email]).to eq(@requester.email)
      expect(ctx[:channel_type]).to eq('GCHAT')
      expect(ctx[:reference_id]).to be_present
    end

    it 'generates reference_id via ServiceBot.thread_unique_ref_id' do
      expect(ServiceBot).to receive(:thread_unique_ref_id).with(
        ticket.requester_id, ticket.display_id, 'ticket', 'dm'
      ).and_return('test-ref-id')

      ctx = service.send(:dm_context)
      expect(ctx[:reference_id]).to eq('test-ref-id')
    end
  end

  describe '#ticket_data (private)' do
    before { @requester.make_current }

    it 'delegates to ticket.as_blueprint with service_bot_ticket_confirmation view' do
      expect_any_instance_of(Helpdesk::Ticket).to receive(:as_blueprint).with(
        hash_including(view: :service_bot_ticket_confirmation)
      ).and_call_original

      service.send(:ticket_data)
    end

    it 'memoizes the result' do
      first = service.send(:ticket_data)
      second = service.send(:ticket_data)
      expect(first).to equal(second)
    end
  end

  describe '#ticket (private)' do
    before { @requester.make_current }

    it 'finds ticket by id from current account' do
      result = service.send(:ticket)
      expect(result).to eq(ticket)
    end

    it 'returns nil when ticket_id does not exist' do
      svc = described_class.new(payload: { ticket_id: -1, user_email: @requester.email })
      expect(svc.send(:ticket)).to be_nil
    end

    it 'memoizes the result' do
      first = service.send(:ticket)
      second = service.send(:ticket)
      expect(first).to equal(second)
    end
  end

  describe '#user (private)' do
    it 'finds user by email from current account' do
      result = service.send(:user)
      expect(result).to eq(@requester)
    end

    it 'returns nil when email does not match' do
      svc = described_class.new(payload: { ticket_id: ticket.id, user_email: 'nonexistent@example.com' })
      expect(svc.send(:user)).to be_nil
    end

    it 'memoizes the result' do
      first = service.send(:user)
      second = service.send(:user)
      expect(first).to equal(second)
    end
  end

  describe '#set_current_user (private)' do
    it 'makes the looked-up user the current user' do
      service.send(:set_current_user)
      expect(User.current).to eq(@requester)
    end
  end

  describe '#format_created_on (private)' do
    before { @requester.make_current }

    it 'returns nil when created_at is nil' do
      expect(service.send(:format_created_on, nil)).to be_nil
    end

    context 'when date is in the current year' do
      it 'formats without year' do
        time = Time.zone.local(Date.current.year, 6, 15, 14, 30, 0)
        result = service.send(:format_created_on, time)
        expect(result).to match(/\A\w{3}, 15 Jun at 2:30 PM\z/)
      end
    end

    context 'when date is in a different year' do
      it 'formats with year' do
        time = Time.zone.local(Date.current.year + 2, 3, 10, 9, 5, 0)
        result = service.send(:format_created_on, time)
        expect(result).to match(/\w{3}, 10 Mar, \d{2} at\s+9:05 AM/)
      end
    end

    it 'strips leading whitespace from time' do
      time = Time.zone.local(Date.current.year, 1, 5, 9, 0, 0)
      result = service.send(:format_created_on, time)
      expect(result).not_to match(/at\s{2,}/)
    end
  end
end
