# frozen_string_literal: true

# Shared setup for requester_update_count integration specs.
#   ticket_requester_update_count_spec.rb — portal field updates (increment)
#   ticket_requester_update_count_lifecycle_spec.rb — no-increment, lifecycle, merge

RSpec.shared_context 'ticket requester update count' do
  include UsersHelper
  include PortalApiHelpers
  include TicketHelper
  include GroupHelper
  include WorkflowsHelper
  include Itil::BoLegoHelper
  include Integration::Core::TicketApiHelper

  let(:agent) { User.find_by(email: 'sample@freshservice.com') }
  let(:account) { Account.current }
  let(:portal_password) { 'TestPassword123!' }

  let(:json_headers) do
    { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }
  end

  let(:agent_auth_headers) do
    json_headers.merge('Authorization' => generate_authorization_header(agent))
  end

  let(:requester) do
    account.make_current
    user = add_new_user(
      account,
      email: "requester-#{SecureRandom.hex(4)}@example.com",
      name: 'Portal Requester',
      active: true
    )
    user.password = portal_password
    user.password_confirmation = portal_password
    user.allow_save = true
    user.save!
    user
  end

  around do |example|
    previous = ActionController::Parameters.action_on_unpermitted_parameters
    ActionController::Parameters.action_on_unpermitted_parameters = nil
    example.run
  ensure
    ActionController::Parameters.action_on_unpermitted_parameters = previous
  end

  before do
    acct = Account.current
    acct.enable_support_v2 unless acct.support_v2_enabled?
    acct.make_current
    Workspace.primary_workspace&.make_current
    setup_main_portal_workspace_mapping(acct) if acct.esm_multiple_portals_itsm?

    allow_any_instance_of(Support::LoginController).to receive(:verify_authenticity_token).and_return(true)
    allow_any_instance_of(Support::V2::TicketsController).to receive(:verify_authenticity_token).and_return(true)
    allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)
  end

  # ── Helpers ──────────────────────────────────────────────────────────────────

  def primary_ws_id
    Workspace.primary_workspace_display_id
  end

  # HTTP requests clear Account.current / Workspace.current thread-locals.
  # Call this before any operation that relies on them after a request.
  def restore_account_context!
    account.make_current
    Workspace.primary_workspace&.make_current
  end

  def ticket_field_by_name(name)
    Helpdesk::TicketField.find_by(
      account_id: account.id,
      workspace_id: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, primary_ws_id],
      name: name.to_s
    )
  end

  def enable_fields_in_portal!(*names)
    names.flatten.compact.each do |n|
      f = ticket_field_by_name(n)
      next unless f

      f.update!(visible_in_portal: true, editable_in_portal: true)
    end
    refresh_field_caches!
  end

  def refresh_field_caches!
    restore_account_context!
    account.clear_ticket_fields_from_cache
    account.clear_all_ticket_custom_fields if account.respond_to?(:clear_all_ticket_custom_fields)
    Workspace.primary_workspace&.clear_ticket_fields_from_cache
    [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, primary_ws_id].each do |ws_id|
      Cache::Memcache::Workspace.clear_field_caches(
        account_id: account.id, entity: 'Helpdesk::TicketField', workspace_id: ws_id
      )
    end
  end

  def sign_in_portal_user!(user:, password:)
    post '/support/login',
         params: { user_session: { email: user.email, password: password } },
         headers: json_headers.merge('Accept' => 'text/html').except('Content-Type')
    expect(response).to have_http_status(:found)
  end

  def build_api_ticket_params(req_user:, **attrs)
    {
      subject: attrs[:subject] || "RUC portal #{SecureRandom.hex(4)}",
      description: attrs[:description] || '<p>desc</p>',
      requester_id: req_user.id,
      type: attrs[:type] || 'Incident',
      status: attrs[:status] || 2,
      priority: attrs[:priority] || 2,
      urgency: attrs[:urgency],
      impact: attrs[:impact],
      source: attrs[:source] || 2,
      group_id: attrs[:group_id],
      department_id: attrs[:department_id],
      responder_id: attrs[:responder_id],
      category: attrs[:category],
      sub_category: attrs[:sub_category],
      item_category: attrs[:item_category],
      headers: agent_auth_headers
    }
  end

  def create_ticket_via_api!(req_user:, **attrs)
    account.make_current
    params = build_api_ticket_params(req_user: req_user, **attrs)
    resp = create_ticket(**params)
    expect(response).to have_http_status(:created)
    display_id = resp.dig('ticket', 'display_id') || resp.dig('ticket', 'id')
    [resp, display_id]
  end

  def portal_update_ticket!(display_id, payload)
    host! account.full_domain
    restore_account_context!
    put "/support/v2/tickets/#{display_id}.json",
        params: { helpdesk_ticket: payload }.to_json,
        headers: json_headers
    expect(response).to(
      have_http_status(:ok),
      lambda do
        "expected 200, got #{response.status}: #{response.body.to_s.byteslice(0, 800)}"
      end
    )
  end

  def reload_count(display_id)
    Helpdesk::Ticket.find_by(display_id: display_id).requester_update_count.to_i
  end

  def seed_requester_update_count!(ticket, value)
    ticket.account.make_current
    slt = ticket.schema_less_ticket
    h = slt.reports_hash.is_a?(Hash) ? slt.reports_hash.deep_dup : {}
    h['init_time'] ||= Time.now.utc.to_fs(:db)
    h['requester_update_count'] = value
    slt.update_columns(reports_hash: h)
    ticket.reload
  end

  def make_field_portal_visible!(field)
    restore_account_context!
    tf = field.is_a?(Helpdesk::NestedTicketField) ? field.ticket_field : field
    tf&.update_columns(visible_in_portal: true, editable_in_portal: true, required_in_portal: false)
    refresh_field_caches!
    field.reload
  end

  def custom_field_payload(field_name, value)
    { custom_field: { field_name.to_s => value } }
  end

  def with_account_inline_sidekiq
    make_account_current do
      Sidekiq::Testing.inline! { yield }
    end
  end

  # Verifies a portal field update increments the count from 0 → 1 on a fresh ticket.
  def assert_field_update_increments!(req_user, update_payload, label:, create_attrs: {})
    _, did = create_ticket_via_api!(req_user: req_user, **create_attrs)
    expect(reload_count(did)).to eq(0), "#{label}: initial count should be 0"
    # API create can replace Rack::Test cookies on CI; re-login so portal PUT stays authenticated.
    sign_in_portal_user!(user: req_user, password: portal_password)
    portal_update_ticket!(did, update_payload)
    expect(reload_count(did)).to eq(1), "#{label}: count should be 1 after update"
  end
end
