# frozen_string_literal: true
require 'spec_helper'
require_relative '../../spec_helper'
require_relative '../../document_generator_helper.rb'

describe DocumentGenerator::StorageAppsController, type: :controller do
  routes { DocumentGenerator::Engine.routes }
  include WorkspaceHelper
  include DocumentGeneratorHelper
  before { setup }

  def setup
    super
    @account.reload
    @agent.make_current
    @primary_ws = Workspace.primary_workspace
    @primary_ws.make_current
  end

  let(:storage_provider) { 'sharepoint_document' }
  let(:storage_provider_id) { MarketplaceConfig::MKP_EXTENSION_IDS['sharepoint_document'] }
  let(:invalid_storage_provider) { 'invalid_provider' }

  let(:storage_apps) do
    [
      { name: 'sharepoint_document', id: storage_provider_id }
    ]
  end

  describe 'GET #index' do

    before do
      allow_any_instance_of(DocumentGenerator::StorageAppsController).to receive(:get_storage_apps).and_return(storage_apps)
    end

    it 'returns a list of storage apps' do
      get :index, format: :json
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body, symbolize_names: true)
      expect(body[:storage_apps]).to eq(storage_apps)
    end

    it 'returns internal server error' do
      allow_any_instance_of(DocumentGenerator::StorageAppsController).to receive(:get_storage_apps).and_return({ error: 'something went wrong' })
      get :index, format: :json
      expect(response).to have_http_status(:internal_server_error)
    end
  end

  describe 'GET #stats' do
    context 'with valid storage_provider' do
      before do
        allow_any_instance_of(DocumentGenerator::StorageAppsController).to receive(:marketplace_installed_storage_apps).and_return(storage_apps)
      end

      it 'returns stats for the provider' do
        get :stats, format: :json, params: { storage_provider: storage_provider }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['stats']).to have_key('template_count')
        expect(body['stats']['template_count']).to eq(0)
      end

      it 'returns correct template count when templates exist' do
        # Create a document template with SharePoint storage provider
        build_doc_template({
          attachment: true,
          name: 'Test SharePoint Storage Template',
          workspace_id: @primary_ws.display_id,
          storage_app_id: storage_provider_id,
          storage_config: { 'storage_path' => 'Test/Path' }
        })
        get :stats, format: :json, params: { storage_provider: storage_provider }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['stats']['template_count']).to eq(1)
      end

      it 'returns zero count for provider with no templates' do
        # Create template with different storage provider
        build_doc_template({ attachment: true, storage_app_id: 99999 })
        get :stats, format: :json, params: { storage_provider: storage_provider }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['stats']['template_count']).to eq(0)
      end

      it 'only counts templates from visible workspaces' do
        # Create template in current workspace
        build_doc_template({
          attachment: true,
          workspace_id: @primary_ws.display_id,
          storage_app_id: storage_provider_id,
          storage_config: { 'storage_path' => 'Test/Path' }
        })
        # Mock visible workspaces to exclude current workspace
        allow(Workspace).to receive(:visible).and_return(double(pluck: [999]))
        get :stats, format: :json, params: { storage_provider: storage_provider }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body['stats']['template_count']).to eq(0)
      end
    end

    context 'with invalid storage_provider' do
      before do
        allow_any_instance_of(DocumentGenerator::StorageAppsController).to receive(:marketplace_installed_storage_apps).and_return([])
      end

      it 'returns bad request with error message' do
        get :stats, format: :json, params: { storage_provider: invalid_storage_provider }
        expect(response).to have_http_status(:bad_request)
        body = JSON.parse(response.body)
        expect(body['error']).to eq(I18n.t('js_translations.document_template.invalid_storage_provider'))
      end
    end
  end

  describe 'DELETE #destroy' do
    before do
      allow(SidekiqWorker).to receive(:enqueue)
      allow_any_instance_of(DocumentGenerator::StorageAppsController).to receive(:marketplace_installed_storage_apps).and_return(storage_apps)
    end

    context 'with valid storage_provider' do
      it 'enqueues StorageDataDestroyer and returns accepted' do
        delete :destroy, format: :json, params: { storage_provider: storage_provider }
        expect(response).to have_http_status(:accepted)
        expect(response.content_type).to include('application/json')
        expect(SidekiqWorker).to have_received(:enqueue).with(
          DocumentGenerator::StorageDataDestroyer,
          hash_including("storage_provider_app_id": storage_provider_id)
        )
      end
    end

    context 'with invalid storage_provider' do
      before do
        allow_any_instance_of(DocumentGenerator::StorageAppsController).to receive(:marketplace_installed_storage_apps).and_return([])
      end

      it 'returns bad request for invalid provider' do
        delete :destroy, format: :json, params: { storage_provider: invalid_storage_provider }
        expect(response).to have_http_status(:bad_request)
        body = JSON.parse(response.body)
        expect(body['error']).to eq(I18n.t('js_translations.document_template.invalid_storage_provider'))
        expect(SidekiqWorker).not_to have_received(:enqueue)
      end
    end
  end

  after do
    @document&.destroy
  end
end
