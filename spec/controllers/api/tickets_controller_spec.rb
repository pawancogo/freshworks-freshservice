# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Freshrelease::TicketsController do
  include FreshreleaseHelper
  include ::Ticket::TicketsTestHelper

  let(:auth_header) do
    generate_fr_jwt
  end

  let(:ticket) { create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Open'), priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low]) }

  before_all do
    @installed_app_data = Integrations::InstalledApplication.create(application: Integrations::Application.find_by(name: 'freshrelease'), configs: { inputs: { domain: 'test.freshrelease-dev.com' } })
    @agent = add_agent(@account, { user_roles_attributes: [role_id: @account.roles.agent_role.id] }).make_current
  end

  before(:each) do
    Current.private_api = true
    @agent.make_current
    request.headers['Authorization'] = "Token #{auth_header}"
    request.headers['run-as-user'] = @agent.email
    request.env['HTTP_ACCEPT'] = 'application/json'
    allow_any_instance_of(Account).to receive(:installed_app_data).and_return(@installed_app_data)
  end

  describe 'Associate project to ticket' do
    it 'must create integrated resource for Ticket with link to FR project' do
      post :bulk_link, format: :json, params: { remote_resource_ids: [ticket.display_id, 15],
        resource_id: 'FR',
        fr_type: 'project',
        version: 'private'
      }, content_type: 'application/json'
      expect(response.status).to eq(200)
      expect(Integrations::IntegratedResource.find_by(local_integratable_id: ticket.display_id, local_integratable_type: 'Helpdesk::Ticket', remote_integratable_id: 'FR')).not_to be_nil
    end
  end

  describe 'Associate project to Ticket' do
    before do
      allow_any_instance_of(Freshrelease::TicketsController).to(receive(:edit_access?).and_return(false))
    end

    it 'must create integrated resource for Ticket with link to FR project' do
      post :bulk_link, format: :json, params: { remote_resource_ids: [ticket.display_id],
        resource_id: 'FR',
        fr_type: 'project',
        version: 'private'
      }, content_type: 'application/json'
      expect(response.status).to eq(200)
    end
  end

  describe 'thows access dienied if not access to parent' do
    before do
      allow_any_instance_of(Freshrelease::AssociationsController).to(receive(:public_api?).and_return(true))
      allow_any_instance_of(Freshrelease::TicketsController).to(receive(:edit_access?).and_return(false))
    end

    it 'should return 403' do
      delete :unlink, format: :json, params: {'version' => 'private', 'fr_type' => 'project', 'id' => ticket.display_id, 'fr_entity_id' => 'FR'}, content_type: 'application/json'
      expect(response.status).to eq(403)
    end
  end

  describe 'throws not found if no association present' do
    it 'should return 404' do
      delete :unlink, format: :json, params: {'version' => 'private', 'fr_type' => 'project', 'id' => ticket.display_id, 'fr_entity_id' => 'FR'}, content_type: 'application/json'
      expect(response.status).to eq(404)
    end
  end

  describe 'fetch associated tickets' do
    it 'should return associated items' do
      get :associated_items, format: :json, params: {'version' => 'private', 'fs_type' => 'Helpdesk::Ticket', 'id' => 'FR'}, content_type: 'application/json'
      expect(response.status).to eq(200)
    end
  end
end
