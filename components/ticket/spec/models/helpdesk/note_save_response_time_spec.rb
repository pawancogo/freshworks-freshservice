# frozen_string_literal: true
require_relative '../../spec_helper'

describe Helpdesk::Note, type: :model do
  include GroupHelper
  include TicketHelper
  include NoteHelper

  before_all do
    @account.make_current
  end

  let(:user) do
    add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id })
  end

  let(:requester) { add_new_user(@account) }

  describe '#save_response_time' do
    let(:group) { create_group(@account, { name: 'Support' }) }
    let(:feedback_source) { Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['feedback'] }
    let(:note_source) { Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] }

    it 'does not set first_response_time for survey feedback when the submitter is an agent (e.g. agent as requester)' do
      ticket = create_ticket({ requester_id: user.id, status: 5, resolution: false }, group)
      ticket.ticket_states.update_column(:first_response_time, nil)

      create_note({ source: feedback_source, ticket_id: ticket.id, user_id: user.id, body: 'survey feedback' })

      expect(ticket.ticket_states.reload.first_response_time).to be_nil
    end

    context 'when the ticket requester is an agent' do
      let(:ticket) { create_ticket({ requester_id: user.id, status: 2, resolution: false }, group) }

      it 'treats a public note from the requester agent as a customer response for categorization' do
        # Classification: High Importance
        # Type: Happy Path
        # Scenario: Agent who is the ticket requester adds a public note (note source); must match customer_response for FCR metrics.
        # Impact: Correct FCR / inbound_count behaviour in analytics when requester uses agent portal.
        note = create_note({
          source: note_source,
          ticket_id: ticket.id,
          user_id: user.id,
          private: false,
          incoming: false,
          body: 'public note from requester agent'
        })
        expect(note.reload.category).to eq(Helpdesk::Note::Constants::CATEGORIES[:customer_response])
      end

      it 'increments inbound_count when the requester agent adds a public note' do
        # Classification: High Importance
        # Type: Happy Path
        # Scenario: Requester-agent public note must run the same inbound_count path as portal customers (FCR inputs).
        # Impact: Analytics FCR / customer reply counts include agent-as-requester public notes.
        expect do
          create_note({
            source: note_source,
            ticket_id: ticket.id,
            user_id: user.id,
            private: false,
            incoming: false,
            body: 'public note from requester agent'
          })
        end.to change { ticket.ticket_states.reload.inbound_count }.by(1)
      end

      it 'does not categorize a private note from the requester agent as customer_response' do
        # Classification: High Importance
        # Type: Edge Case
        # Scenario: Customer-side logic applies only to public notes; private stays agent-private category.
        # Impact: Internal/private notes from requester agents are not mixed into customer/FCR metrics.
        note = create_note({
          source: note_source,
          ticket_id: ticket.id,
          user_id: user.id,
          private: true,
          incoming: false,
          body: 'private note from requester agent'
        })
        expect(note.reload.category).to eq(Helpdesk::Note::Constants::CATEGORIES[:agent_private_response])
      end

      it 'categorizes as third_party_response when non licensed user addes a private note' do
        # Classification: High Importance
        # Type: Edge Case
        # Scenario: update_category should prioritize third_party_response only for customer users with third-party forwarded reply shape.
        # Impact: Preserves historical third-party reporting semantics for customer-origin forwards.
        note = create_note({
          source: note_source,
          ticket_id: ticket.id,
          user_id: user.id,
          private: true,
          incoming: true,
          body: 'forwarded response'
        })
        allow(note.user).to receive(:customer?).and_return(true)
        allow(note).to receive(:replied_by_third_party?).and_return(true)
        allow(note).to receive(:requester_response_author?).and_return(true)

        note.safe_send(:update_category)
        expect(note.category).to eq(Helpdesk::Note::Constants::CATEGORIES[:third_party_response])
      end
    end

    # Exercises `user.customer? && replied_by_third_party?` in Helpdesk::Note::Callbacks#update_category
    # (third_party_response branch) without stubbing #replied_by_third_party?—real ticket fwd_emails setup.
    context 'when a portal customer replies on the third-party forwarded-email path' do
      let(:customer_ticket) { create_ticket({ requester_id: requester.id, status: 2, resolution: false }, group) }

      before do
        customer_ticket.cc_email = Helpdesk::Ticket.default_cc_hash.merge(fwd_emails: [requester.email])
        customer_ticket.save!
      end

      it 'categorizes as third_party_response from real replied_by_third_party? (customer + private incoming note on fwd list)' do
        # Classification: High Importance
        # Type: Edge Case
        # Scenario: Customer private incoming note on a ticket where their email is in fwd_emails (forward thread).
        # Impact: Third-party conversation category used for reporting when reply matches forwarded-address semantics.
        note = create_note({
          source: note_source,
          ticket_id: customer_ticket.id,
          user_id: requester.id,
          private: true,
          incoming: true,
          body: 'third-party reply on forwarded thread'
        })

        expect(requester.reload.customer?).to be(true)
        expect(note.category).to eq(Helpdesk::Note::Constants::CATEGORIES[:third_party_response])
      end
    end
  end

  describe '#update_agent_level_resp_time' do
    let(:group) { create_group(@account, { name: 'Support' }) }
    let(:note) { Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] }

    it 'persists agent_resp_time_by_bhrs from BusinessCalendar business_time_until' do
      ticket = create_ticket({ requester_id: user.id, status: 5, resolution: false }, group)
      ticket.ticket_states.update_columns(first_response_time: Time.current, agent_responded_at: 1.hour.ago)
      note = create_note({ source: note, ticket_id: ticket.id, user_id: user.id, body: 'agent reply', private: false })

      allow(BusinessCalendar).to receive(:execute).and_yield
      # business_time_until is mixed in at runtime; plain doubles avoid verifying double errors on TimeWithZone.
      from_twz = double('from_time_twz')
      to_twz = double('to_time_twz')
      allow(from_twz).to receive(:business_time_until).with(to_twz, anything).and_return(4500)
      allow(Time.zone).to receive(:parse).and_return(from_twz, to_twz)

      note.send(:update_agent_level_resp_time, ticket.ticket_states.reload)

      expect(note.schema_less_note.reload.agent_resp_time_by_bhrs).to eq(4500)
    end

    it 'does not call schema_less_note.update for agent_resp_time_by_bhrs when business_time_until returns nil after BusinessCalendar.execute' do
      ticket = create_ticket({ requester_id: requester.id, status: 5, resolution: false }, group)
      ticket.ticket_states.update_columns(first_response_time: Time.current, agent_responded_at: 1.hour.ago)

      # create_note runs after_commit → save_response_time → set_first_response_time →
      # business_hrs_calculation, which calls Time.zone.parse. Stubs must not be active here
      # or parse/business_time_until doubles break those code paths (see ticket_state.rb:141).
      agent_note = create_note({ source: note, ticket_id: ticket.id, user_id: user.id, body: 'agent reply', private: false })

      # Seed so we can prove update_agent_level_resp_time skips persisting when bhrs is nil (note.rb:368).
      agent_note.schema_less_note.update!(agent_resp_time_by_bhrs: 12_345)

      allow(BusinessCalendar).to receive(:execute).and_yield
      from_twz = double('from_time_twz')
      to_twz = double('to_time_twz')
      allow(from_twz).to receive(:business_time_until).with(to_twz, anything).and_return(nil)
      allow(Time.zone).to receive(:parse).and_return(from_twz, to_twz)

      agent_note.send(:update_agent_level_resp_time, ticket.ticket_states.reload)

      expect(agent_note.schema_less_note.reload.agent_resp_time_by_bhrs).to eq(12_345)
    end

    it 'persists avg_agent_response_time_by_bhrs on ticket_state when an agent replies to another user ticket when flag enabled' do
      allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      ticket = create_ticket({ requester_id: requester.id, status: 5, resolution: false }, group)
      ticket.ticket_states.update_columns(first_response_time: Time.current, agent_responded_at: 1.hour.ago)

      allow(BusinessCalendar).to receive(:execute).and_yield
      from_twz = double('from_time_twz')
      to_twz = double('to_time_twz')
      allow(from_twz).to receive(:business_time_until).with(to_twz, anything).and_return(4500)
      # Extra parse calls in save_response_time (note-level resp time, first response, etc.) repeat last value per RSpec.
      allow(Time.zone).to receive(:parse).and_return(from_twz, to_twz, from_twz, to_twz, from_twz, to_twz)

      create_note({ source: note, ticket_id: ticket.id, user_id: user.id, body: 'agent reply', private: false })
      expect(ticket.ticket_states.reload.avg_agent_response_time_by_bhrs).to eq(4500.0)
    end

    it 'persist agent_resp_time_by_bhrs on schema_less_note but avg_agent_response_time_by_bhrs will not calculate if is disabled' do
      allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(false)
      ticket = create_ticket({ requester_id: requester.id, status: 5, resolution: false }, group)
      ticket.ticket_states.update_columns(first_response_time: Time.current, agent_responded_at: 1.hour.ago)

      allow(BusinessCalendar).to receive(:execute).and_yield
      from_twz = double('from_time_twz')
      to_twz = double('to_time_twz')
      allow(from_twz).to receive(:business_time_until).with(to_twz, anything).and_return(4500)
      # Extra parse calls in save_response_time (note-level resp time, first response, etc.) repeat last value per RSpec.
      allow(Time.zone).to receive(:parse).and_return(from_twz, to_twz, from_twz, to_twz, from_twz, to_twz)

      agent_note = create_note({ source: note, ticket_id: ticket.id, user_id: user.id, body: 'agent reply', private: false })
      expect(agent_note.schema_less_note.reload.agent_resp_time_by_bhrs).to eq(4500)
      expect(ticket.ticket_states.reload.avg_agent_response_time_by_bhrs).to eq(nil)
    end

    it 'does not set first_response_time when the author is on requesters_list (e.g. agent-as-requester public note)' do
      ticket = create_ticket({ requester_id: user.id, status: 5, resolution: false }, group)
      ticket.ticket_states.update_column(:first_response_time, nil)

      create_note({ source: note, ticket_id: ticket.id, user_id: user.id, body: 'reply as requester', private: false })

      expect(ticket.ticket_states.reload.first_response_time).to be_nil
    end
  end
end
