# frozen_string_literal: true

RSpec.describe 'Support Portal Ticket Creation — workspace ID validation', type: :request do
  include Integration::WorkspaceApiHelper

  before_all do
    @account = make_account_current
    @account.enable_support_v2 unless @account.support_v2_enabled?
  end

  let_it_be(:admin_user) { User.find_by!(email: 'sample@freshservice.com') }

  let(:cookie_headers) do
    {
      'Content-Type' => 'application/x-www-form-urlencoded',
      'Accept' => 'application/json',
      'HTTP_HOST' => 'localhost.freshgenie.com',
      'HTTP_COOKIE' => generate_cookie(admin_user)
    }
  end

  let(:primary_workspace) { @account.workspaces.find_by!(primary: true) }

  let(:draft_workspace_display_id) do
    @account.make_current
    next_id = @account.workspaces.maximum(:display_id).to_i + 1
    @account.workspaces.create!(
      name: "Draft WS #{SecureRandom.hex(4)}",
      description: 'Draft workspace for portal ticket test',
      state: Workspace::Constants::WORKSPACE_STATE[:draft],
      template_type: Workspace::Constants::TEMPLATE_TYPE[:it],
      primary: false,
      display_id: next_id
    )
    @account.clear_workspaces_from_cache
    next_id
  end

  let(:invalid_workspace_id) { primary_workspace.display_id + 9999 }

  before do
    @account.make_current
    ensure_domain_mapping!
    ensure_portal_anonymous_tickets!
  end

  after do
    Account.reset_current_account
    Thread.current[:workspace] = nil
  end

  describe 'POST /support/v2/tickets' do
    context 'with draft workspace ID (non-login)' do
      it 'returns 422 with invalid workspace error', testID: '61699744' do
        post '/support/v2/tickets',
             params: ticket_form_params(workspace_id: draft_workspace_display_id),
             headers: non_login_headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json.dig('error', 'mandatory')).to include('Please specify a valid workspace ID.')
      end
    end

    context 'with invalid (non-existent) workspace ID' do
      it 'returns 422 with invalid workspace error', testID: '61699745' do
        post '/support/v2/tickets',
             params: ticket_form_params(workspace_id: invalid_workspace_id),
             headers: cookie_headers

        expect(response).to have_http_status(:unprocessable_entity)
        json = JSON.parse(response.body)
        expect(json.dig('error', 'mandatory')).to include('Please specify a valid workspace ID.')
      end
    end

    context 'with active workspace ID' do
      it 'creates a ticket successfully', testID: '61699896' do
        post '/support/v2/tickets',
             params: ticket_form_params(workspace_id: primary_workspace.display_id),
             headers: cookie_headers

        expect(response).to have_http_status(:created)
        json = JSON.parse(response.body)
        expect(json['error']).to be_nil
        expect(json['id']).to be_a(Integer)
      end
    end
  end

  private

  def non_login_headers
    {
      'Content-Type' => 'application/x-www-form-urlencoded',
      'Accept' => 'application/json',
      'HTTP_HOST' => 'localhost.freshgenie.com'
    }
  end

  def ticket_form_params(workspace_id:)
    subject = "PortalTicket #{SecureRandom.hex(6)}"
    {
      helpdesk_ticket: {
        workspace_id: workspace_id,
        email: admin_user.email,
        subject: subject,
        ticket_body_attributes: {
          description_html: "<p>#{subject}</p>"
        }
      }
    }
  end

  def ensure_domain_mapping!
    return if DomainMapping.exists?(domain: 'localhost.freshgenie.com')

    DomainMapping.find_or_create_by!(domain: 'localhost.freshgenie.com') do |dm|
      dm.account_id = @account.id
      dm.portal_id = @account.main_portal_from_cache&.id
    end
  end

  def ensure_portal_anonymous_tickets!
    portal = @account.main_portal_from_cache || @account.main_portal
    return if portal.config_enabled?(:anonymous_tickets)

    portal.update!(configs: (portal.configs || {}).merge(anonymous_tickets: true))
    portal.clear_portal_cache if portal.respond_to?(:clear_portal_cache)
  end
end
