# frozen_string_literal: true

# Request specs for Helpdesk tags in multi-workspace (ITSM) accounts.
# Add examples under the describe blocks below; link manual TCs via testID when applicable.

require_relative '../../integration_spec_helper'

RSpec.describe 'Helpdesk tags — multi-workspace', type: :request do
  include Integration::Core::TicketApiHelper
  include WorkspaceHelper

  let(:user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) { {} }
  let(:api_headers) do
    {
      'Authorization' => generate_authorization_header(user),
      'Content-Type' => 'application/json'
    }
  end
  let(:hr_workspace) {  create_workspaces({name: 'HR', template_type: 2, display_id: 3, primary: false}) }
  let(:it_workspace_id) { Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

  let(:tag_name) { "Freshworks-#{SecureRandom.hex(4)}" }

  before do
    @account = make_account_current
    host! @account.full_domain
    @account.make_current
  end

  describe 'Tags create central publish' do
    before do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    end

    it 'lists a tag in HR and central publish happens if a new tag created in another workspace', testID: 'TC-61828047' do
      Sidekiq::Testing.inline! do
        create_ticket(
          subject: 'IT Ticket',
          description: 'Test Description',
          email: user.email,
          priority: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent],
          status: 2,
          workspace_id: it_workspace_id,
          tags: [tag_name],
          headers: api_headers
        )
      end
      expect(response).to have_http_status(:created)
      @account.make_current
      tag = Account.current.tags.find_by!(name: tag_name)

      expect_any_instance_of(Helpdesk::Tag).to receive(:push_to_central_v2).once do |published_tag|
        expect(published_tag.id).to eq(tag.id)
      end.and_call_original

      Sidekiq::Testing.inline! do
        create_ticket(
          subject: 'HR Ticket',
          description: 'Test Description',
          email: user.email,
          priority: Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN[:urgent],
          status: 2,
          workspace_id: hr_workspace.display_id,
          tags: [tag_name],
          headers: api_headers
        )
      end
      expect(response).to have_http_status(:created)
    end
  end
end
