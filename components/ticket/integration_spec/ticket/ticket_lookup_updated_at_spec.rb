# frozen_string_literal: true

require Rails.root.join('spec/support/ticket_helper.rb')
RSpec.describe 'PUT /support/v2/tickets/:id — lookup-only update advances updated_at (FS-344878)', type: :request do
  include TicketHelper
  include FactoryBot::Syntax::Methods

  before_all do
    @account = Account.find_by!(full_domain: 'localhost.freshgenie.com')
    @account.make_current
    Workspace.primary_workspace&.make_current

    @agent = create(:user_agent)
    @lookup_agent = create(:user_agent)

    @lookup_field = create_ticket_lookup_field(data_source: 3)
  end

  after(:all) do
    @lookup_field&.destroy
  end

  let(:auth_headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(@agent),
      'HTTP_COOKIE' => generate_cookie(@agent)
    }
  end

  def create_test_ticket
    @account.make_current
    ticket = create_ticket(requester_id: @agent.id)
    ticket.update_column(:updated_at, 2.days.ago)
    ticket.reload
    ticket
  end

  describe 'lookup-field-only update' do
    it 'advances updated_at when only a lookup custom field value changes' do
      ticket = create_test_ticket
      original_updated_at = ticket.updated_at

      put "/support/v2/tickets/#{ticket.display_id}",
          params: { helpdesk_ticket: { custom_field: { @lookup_field.name => @lookup_agent.id } } }.to_json,
          headers: auth_headers

      expect(response).to have_http_status(:ok)

      ticket.reload
      expect(ticket.updated_at).to be > original_updated_at
    end
  end

  describe 'standard field update (no regression)' do
    it 'advances updated_at when only priority changes' do
      ticket = create_test_ticket
      original_updated_at = ticket.updated_at

      put "/support/v2/tickets/#{ticket.display_id}",
          params: { helpdesk_ticket: { priority: 3 } }.to_json,
          headers: auth_headers

      expect(response).to have_http_status(:ok)

      ticket.reload
      expect(ticket.updated_at).to be > original_updated_at
    end
  end

  describe 'no spurious bump' do
    it 'does not advance updated_at when re-submitting identical lookup value' do
      ticket = create_test_ticket

      put "/support/v2/tickets/#{ticket.display_id}",
          params: { helpdesk_ticket: { custom_field: { @lookup_field.name => @lookup_agent.id } } }.to_json,
          headers: auth_headers
      expect(response).to have_http_status(:ok)

      ticket.reload
      ticket.update_column(:updated_at, 2.days.ago)
      ticket.reload
      original_updated_at = ticket.updated_at

      put "/support/v2/tickets/#{ticket.display_id}",
          params: { helpdesk_ticket: { custom_field: { @lookup_field.name => @lookup_agent.id } } }.to_json,
          headers: auth_headers

      expect(response).to have_http_status(:ok)

      ticket.reload
      expect(ticket.updated_at).to eq(original_updated_at)
    end
  end
end
