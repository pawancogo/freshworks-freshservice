# frozen_string_literal: true

# Integration tests: avg_agent_response_time_by_bhrs — core logic, multi-channel, edge cases.
# Calendar / extended BH scenarios: avg_agent_response_time_by_bhrs_business_hours_spec.rb
#
# Validates that ticket_states.avg_agent_response_time_by_bhrs is correctly
# computed as the arithmetic mean of business-hour seconds between successive
# qualifying agent public events (reply or public note). First interval starts
# from ticket.created_at. Requester replies, agent private notes, and
# system/automation messages are ignored.
#
# Field is NULL when zero qualifying events exist. Metric is recomputed only
# on new agent public reply/note, not on unrelated ticket field updates.
# Reference PR: https://github.com/freshdesk/itildesk/pull/39451/

require_relative '../../integration_spec_helper'

RSpec.describe 'Avg agent response time by BH — core, channels, edge cases', type: :request do
  include_context 'avg agent response time by bhrs'

  # ════════════════════════════════════════════════════════════════════════════
  #  CORE LOGIC
  # ════════════════════════════════════════════════════════════════════════════

  describe 'Core logic' do
    it 'first interval measured from created_at; agent_responded_at updated',
       testID: 'TC-61820809' do

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'First interval check')

      # R1 at 11 AM (reply, source=email) → interval from created_at(10 AM) = 1h = 3600s
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Agent R1')

      ticket.reload
      ts = ticket.ticket_states
      expect(ts.agent_responded_at).to be > ticket.created_at
      expect(ts.avg_agent_response_time_by_bhrs).to eq(3_600.0)
    end

    it 'requester public reply does not add interval or change anchor',
       testID: 'TC-61820810' do

      enabled_support_v2 = false
      enabled_support_v2 = setup_portal!
      req = requester_user
      make_account_current
      update_default_calendar(working_hours: bh_weekday_hours('8:00 am', '6:00 pm'))

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'Requester reply check', email: req.email)

      # Agent R1 at 11 AM → 3600s
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent R1')
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Requester replies at 12 PM — must NOT shift the anchor
      travel_to base_monday.change(hour: 12, min: 0, sec: 0)
      sign_in_portal_user!(user: req, password: portal_password)
      add_requester_portal_reply(ticket_id: ticket_id, body_text: 'Customer follow-up')
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Agent R2 at 2 PM — interval from R1(11 AM) = 3h = 10800s (NOT from requester reply at 12 PM)
      # avg = (3600 + 10800) / 2 = 7200
      travel_to base_monday.change(hour: 14, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent R2')
      expect(reload_metric(ticket)).to eq(7_200.0)
    ensure
      teardown_portal_setup!(enabled_support_v2: enabled_support_v2)
    end

    it 'agent-as-requester: public reply and public note are requester-side (avg agent BH metric stays nil)',
       testID: 'TC-61821366' do

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(
        subject: 'Agent as requester', requester_id: admin_user.id
      )
      expect(reload_metric(ticket)).to be_nil

      # FS-343050: requester_response_author? is true for licensed agents on the
      # ticket requesters_list when the conversation is public — regardless of
      # note vs email reply source. save_response_time uses this for the first
      # branch only; avg_agent_response_time_by_bhrs is updated only in the
      # agent public branch, so agent-as-requester public events do not qualify.
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_email_reply(ticket: ticket, body_text: 'Agent-requester email reply')
      expect(reload_metric(ticket)).to be_nil

      travel_to base_monday.change(hour: 12, min: 0, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Agent-requester ticket reply')
      expect(reload_metric(ticket)).to be_nil

      travel_to base_monday.change(hour: 14, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent-requester public note')
      expect(reload_metric(ticket)).to be_nil
    end

    it 'agent private notes do not add an interval',
       testID: 'TC-61820811' do

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'Private note check')

      # Agent R1 at 11 AM → 3600s
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent R1')
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Private note at 12 PM — metric unchanged
      travel_to base_monday.change(hour: 12, min: 0, sec: 0)
      add_agent_private_note(ticket_id: ticket_id, body_text: 'Private note - ignored')
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Agent R2 at 2 PM (reply, source=email) → interval from R1(11 AM) = 3h. avg = (3600+10800)/2 = 7200
      travel_to base_monday.change(hour: 14, min: 0, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Agent R2')
      expect(reload_metric(ticket)).to eq(7_200.0)
    end

    it 'system/automation-authored public messages are ignored',
       testID: 'TC-61820812' do

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'System note check')

      # Agent R1 at 11 AM → 3600s
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent R1')
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Automation public note at 12 PM (Itil::Action#add_ticket_note / system user).
      # save_response_time returns early because user.system_user? → metric unchanged.
      travel_to base_monday.change(hour: 12, min: 0, sec: 0)
      ticket_obj = Helpdesk::Ticket.find_by!(display_id: ticket_id, account_id: Account.current.id)
      notes_before = Helpdesk::Note.where(
        notable_id: ticket_obj.id, notable_type: 'Helpdesk::Ticket',
        account_id: Account.current.id
      ).count

      system_note = add_system_automation_public_note(ticket: ticket_obj)
      expect(system_note.user_id).to eq(Account.current.system_user_from_cache.id)
      expect(system_note.private?).to be(false)

      notes_after = Helpdesk::Note.where(
        notable_id: ticket_obj.id, notable_type: 'Helpdesk::Ticket',
        account_id: Account.current.id
      ).count
      expect(notes_after).to be > notes_before,
        "System note was not created (before: #{notes_before}, after: #{notes_after})"
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Agent R2 at 2 PM → interval from R1(11 AM) = 3h. avg = (3600+10800)/2 = 7200
      travel_to base_monday.change(hour: 14, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent R2')
      expect(reload_metric(ticket)).to eq(7_200.0)
    end
  end

  # ════════════════════════════════════════════════════════════════════════════
  #  AGENT-AS-REQUESTER: public replies and API notes are requester-side (FS-343050)
  # ════════════════════════════════════════════════════════════════════════════

  describe 'Agent-as-requester: reply vs note distinction' do
    it 'public replies and public notes from the requester agent are requester responses (metric stays nil)',
       testID: 'TC-61820807' do

      travel_to base_monday.change(hour: 9, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(
        subject: 'Agent-as-requester reply vs note', requester_id: admin_user.id
      )

      # Ticket reply (source=email): requester_response_author? → save_response_time
      # requester branch only — no avg_agent_response_time_by_bhrs update.
      travel_to base_monday.change(hour: 9, min: 30, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Agent reply 1 (requester branch)')
      expect(reload_metric(ticket)).to be_nil

      # Public note (source=note): same predicate — still requester branch for
      # agent-as-requester; not treated as a qualifying agent response for XLA avg.
      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent note 1')
      expect(reload_metric(ticket)).to be_nil

      travel_to base_monday.change(hour: 10, min: 45, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Agent reply 2')
      expect(reload_metric(ticket)).to be_nil

      travel_to base_monday.change(hour: 12, min: 45, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent note 2')
      expect(reload_metric(ticket)).to be_nil
    end
  end

  # ════════════════════════════════════════════════════════════════════════════
  #  RECALCULATION: Only on agent public events, not on field updates
  # ════════════════════════════════════════════════════════════════════════════

  describe 'Recalculation triggers' do
    it 'metric unchanged after field update, recomputed after new agent reply',
       testID: 'TC-61820818' do

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'Recalc triggers')

      # Reply 1 at 11 AM → 1h = 3600s
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Agent reply 1')
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Priority change at 12 PM must NOT recalculate
      travel_to base_monday.change(hour: 12, min: 0, sec: 0)
      make_account_current
      Sidekiq::Testing.inline! do
        update_ticket(ticket_id: ticket_id, headers: api_headers, priority: 3)
      end
      expect(response).to have_http_status(:ok)
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Reply 2 at 2 PM (reply, source=email) → interval from 11 AM = 3h = 10800s
      # avg = (3600 + 10800) / 2 = 7200
      travel_to base_monday.change(hour: 14, min: 0, sec: 0)
      add_agent_reply(ticket_id: ticket_id, body_text: 'Agent reply 2')
      expect(reload_metric(ticket)).to eq(7_200.0)
    end
  end

  # ════════════════════════════════════════════════════════════════════════════
  #  MULTI-CHANNEL: API, email, mobile, mixed
  #  The metric is source-agnostic; these tests verify correct computation
  #  regardless of the channel notes arrive through.
  # ════════════════════════════════════════════════════════════════════════════

  describe 'Multi-channel replies' do
    it 'all replies via API: correct arithmetic mean',
       testID: 'TC-61820819' do

      travel_to base_monday.change(hour: 9, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'All via API')

      # Replies at 10 AM (3600s), 12 PM (7200s), 3 PM (10800s)
      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'API reply 1')
      travel_to base_monday.change(hour: 12, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'API reply 2')
      travel_to base_monday.change(hour: 15, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'API reply 3')

      # avg = (3600 + 7200 + 10800) / 3 = 7200
      expect(reload_metric(ticket)).to eq(7_200.0)
    end

    it 'all replies via email client (IncomingEmailHandler): correct arithmetic mean',
       testID: 'TC-61820820' do

      travel_to base_monday.change(hour: 9, min: 0, sec: 0)
      _ticket_id, ticket = create_test_ticket(subject: 'All via email')

      # Agent replies from their email client (e.g. Gmail). The email arrives
      # via IncomingEmailHandler (incoming channel, note source for agents).
      # Agent reply 9.30 AM. Ticket created_at 9 AM. => 9.30 - 9 = 30 minutes = 1800 seconds
      travel_to base_monday.change(hour: 9, min: 30, sec: 0)
      add_agent_email_reply(ticket: ticket, body_text: 'Email reply 1')
      expect(reload_metric(ticket)).to eq(1_800.0)

      # Agent reply 11 AM. agent last reply 9.30 AM. => 11 - 9.30 = 1.5 hours = 5400 seconds
      # Intervals: 30m(1800) + 90m(5400). avg = (1800+5400)/2 = 3600
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_email_reply(ticket: ticket, body_text: 'Email reply 2')
      expect(reload_metric(ticket)).to eq(3_600.0)
    end

    it 'all replies via mobile app (helpdesk conversations): correct arithmetic mean',
       testID: 'TC-61820821' do

      travel_to base_monday.change(hour: 9, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'All via mobile')

      # POST /helpdesk/tickets/:id/conversations/note with native mobile User-Agent
      travel_to base_monday.change(hour: 9, min: 15, sec: 0)
      add_agent_mobile_note(ticket_id: ticket_id, body_text: 'Mobile reply 1')
      travel_to base_monday.change(hour: 9, min: 45, sec: 0)
      add_agent_mobile_note(ticket_id: ticket_id, body_text: 'Mobile reply 2')

      # Intervals: 15m(900) + 30m(1800). avg = (900+1800)/2 = 1350
      expect(reload_metric(ticket)).to eq(1_350.0)
    end

    it 'mixed channels (API note, incoming email, mobile, API note): correct arithmetic mean',
       testID: 'TC-61820823' do

      travel_to base_monday.change(hour: 9, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'Mixed channel replies')

      # Reply 1 via API note (POST /api/v2/tickets/:id/notes) at +30m
      travel_to base_monday.change(hour: 9, min: 30, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Web/API reply')

      # Reply 2 via email client → IncomingEmailHandler at +60m
      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      add_agent_email_reply(ticket: ticket, body_text: 'Email reply')

      # Reply 3 via mobile app (helpdesk conversations) at +105m
      travel_to base_monday.change(hour: 10, min: 45, sec: 0)
      add_agent_mobile_note(ticket_id: ticket_id, body_text: 'Mobile reply')

      # Reply 4 via API note at +225m
      travel_to base_monday.change(hour: 12, min: 45, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'API reply')

      # Intervals: 30m(1800), 30m(1800), 45m(2700), 120m(7200)
      # avg = (1800 + 1800 + 2700 + 7200) / 4 = 3375
      expect(reload_metric(ticket)).to eq(3_375.0)
    end
  end

  # ════════════════════════════════════════════════════════════════════════════
  #  EDGE CASES
  # ════════════════════════════════════════════════════════════════════════════

  describe 'Edge cases' do
    it 'metric is NULL when zero qualifying agent public replies exist',
       testID: 'TC-61820814' do

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)

      _ticket_id_a, ticket_a = create_test_ticket(subject: 'NULL - no conversation')
      expect(ticket_a.ticket_states.avg_agent_response_time_by_bhrs).to be_nil

      ticket_id_b, ticket_b = create_test_ticket(subject: 'NULL - private notes only')
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_private_note(ticket_id: ticket_id_b, body_text: 'Private note 1')
      add_agent_private_note(ticket_id: ticket_id_b, body_text: 'Private note 2')
      expect(reload_metric(ticket_b)).to be_nil
    end

    it 'editing an agent reply does not change the metric',
       testID: 'TC-61820815' do

      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_id, ticket = create_test_ticket(subject: 'Edit no change')

      # Reply at 11 AM → 1h = 3600s
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      add_agent_public_note(ticket_id: ticket_id, body_text: 'Original agent reply')
      note_response = parse_response_body
      conversation_id = note_response.dig('conversation', 'id')
      expect(reload_metric(ticket)).to eq(3_600.0)

      # Editing the reply body must not recalculate
      travel_to base_monday.change(hour: 12, min: 0, sec: 0)
      update_conversation(
        conversation_id: conversation_id,
        body: { body: 'Edited reply text' },
        headers: api_headers
      )
      expect(response).to have_http_status(:ok)
      expect(reload_metric(ticket)).to eq(3_600.0)
    end

    it 'merged tickets recompute average over combined timeline',
       testID: 'TC-61820816' do

      # Agent API + merge only — no portal (avoids enable_support_v2 / portal mapping).
      merge_headers = json_headers.merge('Authorization' => generate_authorization_header(admin_user))

      travel_to base_monday.change(hour: 9, min: 0, sec: 0)
      ticket_a_id, ticket_a = create_test_ticket(subject: 'Merge - Ticket A')
      travel_to base_monday.change(hour: 11, min: 0, sec: 0)
      make_account_current
      create_ticket_note(
        ticket_id: ticket_a_id,
        body: { body: 'Ticket A reply', private: false },
        headers: api_headers
      )
      expect(response).to have_http_status(:created)
      expect(reload_metric(ticket_a)).to eq(7_200.0)

      # Ticket B: created 10 AM, reply at 2 PM (4h = 14400s)
      # Pre-merge avg B = 14400
      travel_to base_monday.change(hour: 10, min: 0, sec: 0)
      ticket_b_id, ticket_b = create_test_ticket(subject: 'Merge - Ticket B')
      travel_to base_monday.change(hour: 14, min: 0, sec: 0)
      make_account_current
      create_ticket_note(
        ticket_id: ticket_b_id,
        body: { body: 'Ticket B reply', private: false },
        headers: api_headers
      )
      expect(response).to have_http_status(:created)
      expect(reload_metric(ticket_b)).to eq(14_400.0)

      # Merge A → B at 3 PM
      travel_to base_monday.change(hour: 15, min: 0, sec: 0)
      Sidekiq::Testing.fake! do
        make_account_current do
          travel_to base_monday.change(hour: 15, min: 0, sec: 0)
          post '/api/v2/merge-tickets',
               params: { source: { ticket_ids: [ticket_a_id] }, target: { ticket_id: ticket_b_id } }.to_json,
               headers: merge_headers
        end
        expect(response).to have_http_status(:success),
          "merge failed: #{response.status} - #{response.body}"

        merge_job = Ticket::MergeTickets.jobs.first
        expect(merge_job).to be_present, 'expected Ticket::MergeTickets to be enqueued'
        merge_args = merge_job['args'].first.deep_symbolize_keys

        make_account_current do
          travel_to base_monday.change(hour: 15, min: 0, sec: 0)
          # Direct perform skips Sidekiq server middleware; symbolize keys like BeforePerform.
          Ticket::MergeTickets.new.perform(merge_args)
        end

        make_account_current do
          Ticket::MergeTickets::Attachment.drain
        end
      end

      # Metric should differ from pre-merge value (14400) — the merge moves
      # source notes to the target and the combined timeline is recomputed.
      post_merge_metric = reload_metric(ticket_b)
      expect(post_merge_metric).not_to eq(14_400.0),
        'metric unchanged after merge — expected recomputation'
      expect(post_merge_metric).to eq(10_800.0)
    end
  end
end
