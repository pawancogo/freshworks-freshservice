# frozen_string_literal: true

# Shared setup for avg_agent_response_time_by_bhrs integration specs.
#
# Spec files:
#   spec/integration/ticket/avg_agent_response_time_by_bhrs_spec.rb — core, channels, edge
#   spec/integration/ticket/avg_agent_response_time_by_bhrs_business_hours_spec.rb — BH calendar

RSpec.shared_context 'avg agent response time by bhrs' do
  include Integration::Core::TicketApiHelper
  include ActiveSupport::Testing::TimeHelpers
  include UsersHelper
  include PortalApiHelpers

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json'
    }
  end
  let(:json_headers) { { 'Content-Type' => 'application/json', 'Accept' => 'application/json' } }
  let(:portal_password) { 'TestPassword123!' }

  # Monday June 1, 2026 — guaranteed weekday, not a seed holiday
  let(:base_monday) { Time.zone.local(2026, 6, 1) }

  let(:requester_user) do
    make_account_current
    user = add_new_user(
      Account.current,
      email: "requester-#{SecureRandom.hex(4)}@example.com",
      name: 'Test Requester',
      active: true
    )
    user.password = portal_password
    user.password_confirmation = portal_password
    user.allow_save = true
    user.save!
    user
  end

  before do
    make_account_current
    allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
    update_default_calendar(working_hours: bh_weekday_hours('8:00 am', '6:00 pm'))
  end

  after { travel_back }

  # Call inside tests that need portal sign-in (TC-61820810, TC-61820817).
  # Kept out of the global before block to avoid side effects on calendar / merge.
  # Returns true when this call enabled support_v2 (not rolled back by transactional fixtures).
  def setup_portal!
    make_account_current
    acct = Account.current
    enabled_support_v2 = !acct.support_v2_enabled?
    acct.enable_support_v2 if enabled_support_v2
    Workspace.primary_workspace&.make_current
    setup_main_portal_workspace_mapping(acct) if acct.esm_multiple_portals_itsm?
    allow_any_instance_of(Support::LoginController).to receive(:verify_authenticity_token).and_return(true)
    allow_any_instance_of(Support::V2::TicketsController).to receive(:verify_authenticity_token).and_return(true)
    update_default_calendar(working_hours: bh_weekday_hours('8:00 am', '6:00 pm'))
    enabled_support_v2
  end

  def teardown_portal_setup!(enabled_support_v2:)
    return unless enabled_support_v2

    make_account_current
    Account.current.disable_support_v2
    Account.current.clear_account_features_cache
  end

  # Same note shape as Itil::Action#add_ticket_note (workflow/automation path).
  def add_system_automation_public_note(ticket:, body_html: '<p>Automated system notification</p>')
    make_account_current
    ticket.reload
    note = ticket.notes.build(private: false)
    note.build_note_body
    note.note_body.body_html = body_html
    note.account_id = ticket.account_id
    note.user_id = Account.current.system_user_from_cache.id
    note.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note']
    note.incoming = false
    note.skip_automation = true
    Sidekiq::Testing.inline! { note.save_note! }
    note
  end

  # ── Helpers ────────────────────────────────────────────────────────────────

  def build_ticket_params(subject, opts)
    params = {
      subject: subject,
      description: opts.delete(:description) || '<p>Integration test ticket</p>',
      status: opts.delete(:status) || 2,
      priority: opts.delete(:priority) || 2,
      type: opts.delete(:type) || 'Incident',
      headers: api_headers
    }
    if opts[:requester_id]
      params[:requester_id] = opts.delete(:requester_id)
    else
      params[:email] = opts.delete(:email) || "requester-#{SecureRandom.hex(4)}@test.com"
    end
    params.merge(opts)
  end

  def create_test_ticket(subject:, **opts)
    make_account_current
    params = build_ticket_params(subject, opts)
    resp = create_ticket(**params)
    expect(response).to have_http_status(:created),
                        "ticket create failed: #{response.status} - #{response.body}"
    ticket_id = resp.dig('ticket', 'display_id') || resp.dig('ticket', 'id')
    ticket = Helpdesk::Ticket.find_by(display_id: ticket_id)
    [ticket_id, ticket]
  end

  def add_agent_public_note(ticket_id:, body_text: 'Agent public reply')
    make_account_current
    Sidekiq::Testing.inline! do
      create_ticket_note(
        ticket_id: ticket_id,
        body: { body: body_text, private: false },
        headers: api_headers
      )
    end
    expect(response).to have_http_status(:created)
  end

  def add_agent_private_note(ticket_id:, body_text: 'Agent private note')
    make_account_current
    Sidekiq::Testing.inline! do
      create_ticket_note(
        ticket_id: ticket_id,
        body: { body: body_text, private: true },
        headers: api_headers
      )
    end
    expect(response).to have_http_status(:created)
  end

  # Email-channel: simulate an agent replying from their email client (e.g. Gmail).
  # Hits POST /email_service (EmailServiceController#create) which instantiates IncomingEmailHandler.
  def build_email_reply_params(ticket:, body_text:)
    acct = Account.current
    email_config = acct.primary_email_config
    # IncomingEmailHandler dedupes on message_id; without it, keys fall back to
    # received_time.to_i (same second on fast CI) and workspace collab Redis can
    # treat same from+subject as duplicate. Real providers always send Message-Id.
    message_id = "<#{SecureRandom.uuid}@integration.itildesk.test>"

    {
      from: admin_user.email,
      to: email_config.to_email,
      envelope: { from: admin_user.email, to: [email_config.to_email] }.to_json,
      subject: "Re: [#{acct.ticket_id_delimiter}#{ticket.human_display_id}]",
      text: body_text,
      html: "<p>#{body_text}</p>",
      attachments: 0,
      headers: '',
      message_id: message_id
    }
  end

  def add_agent_email_reply(ticket:, body_text: 'Agent email reply')
    make_account_current
    allow_any_instance_of(EmailServiceController)
      .to receive(:check_account_status).and_return(nil)

    email_params = build_email_reply_params(ticket: ticket, body_text: body_text)
    Sidekiq::Testing.inline! do
      post '/email_service',
           params: email_params,
           headers: { 'Authorization' => EMAIL_SERVICE_CONFIG[:incoming_email_api_key1] }
    end
    expect(response.status).to eq(200),
      "email_service failed: #{response.status} - #{response.body}"
  end

  # Mobile-channel: POST /api/_/tickets/:id/notes with native mobile User-Agent.
  # This is the endpoint the Freshservice mobile app calls.
  def add_agent_mobile_note(ticket_id:, body_text: 'Agent mobile reply')
    make_account_current
    mobile_ua = Mobile::Constants::INDEXED_SUPPORTED_MOBILE_AGENTS.first
    mobile_headers = {
      'Authorization' => generate_authorization_header(admin_user),
      'Content-Type' => 'application/json',
      'User-Agent' => mobile_ua
    }
    Sidekiq::Testing.inline! do
      post "/api/_/tickets/#{ticket_id}/notes",
           params: { body: body_text, private: false }.to_json,
           headers: mobile_headers
    end
    expect(response.status).to be_in([200, 201]),
      "mobile note failed: #{response.status} - #{response.body}"
  end

  # Ticket reply (source=email). For agent-as-requester, public replies use the
  # requester branch in save_response_time when requester_response_author? is true.
  def add_agent_reply(ticket_id:, body_text: 'Agent reply')
    make_account_current
    Sidekiq::Testing.inline! do
      create_ticket_reply(
        ticket_id: ticket_id,
        body: { body: body_text },
        headers: api_headers
      )
    end
    expect(response).to have_http_status(:created),
      "reply failed: #{response.status} - #{response.body}"
  end

  def sign_in_portal_user!(user:, password:)
    post '/support/login',
         params: { user_session: { email: user.email, password: password } },
         headers: { 'Accept' => 'text/html' }
    expect(response).to have_http_status(:found)
  end

  def add_requester_portal_reply(ticket_id:, body_text: 'Requester reply')
    make_account_current
    Sidekiq::Testing.inline! do
      post "/support/v2/tickets/#{ticket_id}/notes",
           params: {
             helpdesk_note: {
               note_body_attributes: { body_html: "<p>#{body_text}</p>" }
             }
           }.to_json,
           headers: json_headers
    end
    expect(response.status).to be_in([200, 201])
  end

  def reload_metric(ticket)
    make_account_current
    ticket.reload
    ticket.ticket_states.avg_agent_response_time_by_bhrs
  end

  def bh_weekday_hours(start_time, end_time)
    (1..5).index_with { { beginning_of_workday: start_time, end_of_workday: end_time } }
  end

  def update_default_calendar(working_hours:, full_week: false)
    make_account_current
    workspace_id = Workspace.current&.display_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    weekdays = full_week ? [0, 1, 2, 3, 4, 5, 6] : [1, 2, 3, 4, 5]
    cal = BusinessCalendar.where(
      account_id: Account.current.id,
      is_default: true,
      workspace_id: workspace_id
    ).first
    cal.business_time_data = {
      working_hours: working_hours,
      weekdays: weekdays,
      fullweek: full_week
    }
    cal.time_zone = Time.zone.name
    cal.version = 2
    cal.save!(validate: false)
    cal
  end
end
