# frozen_string_literal: true
require 'rails_helper'
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

describe Support::V2::UserAssetsController do
  include WorkspaceHelper
  include Catalog::ItemHelper
  include UsersHelper
  include NoteHelper
  include DocumentGeneratorHelper

  let(:current_user) { create_dummy_customer }
  let(:parsed_response) { JSON.parse(response.body) }

  before do
    setup
    allow(controller).to receive(:current_user).and_return(current_user)
  end

  shared_context 'with documents setup' do
    let(:category) { create_service_category }
    let(:service_item) { create_service_item(category.id) }
    let(:primary_ws) {  Workspace.primary_workspace }
    let(:test_role) { create_role(privilege_list: %w[manage_tickets edit_note]) }
    let(:test_agent) { add_test_esm_agent(@account, workspace_info: [{ workspace_id: primary_ws.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }], role: test_role.id) }

    before do
      log_in(test_agent)
      service_request = create_service_request({ requester_id: current_user.id, workspace_id: primary_ws.display_id })
      ticket_note = create_note({ source: service_request.source, ticket_id: service_request.id, user_id: test_agent.id })
      requested_item = create_catalog_requested_item(service_request.id, service_item.id, 1)
      build_doc_template({attachment: true})
      document_temp = @document
      catalog_requested_doc = Catalog::RequestedDocument.new(requested_item_id: requested_item.id, note_id: ticket_note.id, template_id: document_temp.id, active: true)
      catalog_requested_doc&.save
      log_in(current_user)
    end
  end

  describe 'GET #documents' do
    context 'when no documents are present' do
      it 'returns an empty array' do
        get :documents, format: :json
        expect(response).to be_successful
        expect(parsed_response['documents']).to match_array([])
      end
    end

    context 'when documents are present', :aggregate_failures do
      include_context 'with documents setup'

      it 'returns documents' do
        get :documents, format: :json
        expect(response).to be_successful
        expect(parsed_response['documents'].count).to eq(1)
      end

      it 'returns an empty array with invalid pagination params' do
        get :documents, params: { page: 2, per_page: 1 }, format: :json
        expect(response).to be_successful
        expect(parsed_response['documents']).to match_array([])
      end
    end
  end

  describe 'GET #index' do
    context 'when no assets are present' do
      it 'returns an empty array' do
        get :index, format: :json
        expect(response).to be_successful
        expect(parsed_response['assets']).to match_array([])
      end
    end
  end

  describe 'GET #softwares' do
    context 'when no softwares are present' do
      it 'returns an empty array' do
        get :softwares, format: :json
        expect(response).to be_successful
        expect(parsed_response['softwares']).to match_array([])
      end
    end
  end

end
