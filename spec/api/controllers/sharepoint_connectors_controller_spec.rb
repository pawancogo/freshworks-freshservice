# frozen_string_literal: true
require 'rspec'
require 'spec_helper'
require 'support/sharepoint_connectors/payload'

RSpec.describe SharepointConnectorsController, type: :controller, v2_controller: true do
  include SharepointConnectors::Payload
  before(:each) do
    setup
    stub_private_api
  end

  def wrap_cname(params)
    { sharepoint_connector: params }
  end

  def disable_sharepoint
    allow_any_instance_of(Account).to receive(:sharepoint?).and_return(false)
  end
  def enable_sharepoint
    allow_any_instance_of(Account).to receive(:sharepoint?).and_return(true)
  end
  def stub_sharepoint_integration
    allow_any_instance_of(Account).to receive(:sharepoint_integration).and_return(double('InstalledApplication'))
  end
  def remove_sharepoint_integration
    allow_any_instance_of(Account).to receive(:sharepoint_integration).and_return(nil)
  end
  def integrated_resource_stub
    double('Sharepoint::Connector',
      id: 100,
      remote_integratable_id: '206ffbd8-29e2-41a4-9a3b-224985ea9640',
      tenant_id: '206ffbd8-29e2-41a4-9a3b-224985ea9640',
      installed_by: 22774,
      domain: 'suryadavinci.sharepoint.com',
      datasource_id: 47,
      selected_sites: ['https://suryadavinci.sharepoint.com/sites/test1']
    )
  end
  describe 'GET #oauth' do
    context 'when Sharepoint feature is not enabled' do
      it 'redirects to marketplace gallery' do
        disable_sharepoint
        log_in(@agent)
        get :oauth, controller_params(version: 'private')
        expect(response).to have_http_status(:found)
        expect(response).to redirect_to('/a/admin/marketplace/gallery?err_msg=sharepoint.feature_not_available')
      end
    end
    context 'when sharepoint app is already integrated' do
      it 'redirects to sharepoint edit endpoint' do
        log_in(@agent)
        enable_sharepoint
        stub_sharepoint_integration
        get :oauth, controller_params(version: 'private')
        expect(response).to have_http_status(:found)
        expect(response).to redirect_to('/a/admin/marketplace/gallery/rd/a/federated/sharepoint/edit')
      end
    end
    context 'when sharepoint app is not already integrated' do
      it 'redirects to microsoft oauth url' do
        log_in(@agent)
        enable_sharepoint
        remove_sharepoint_integration
        allow(Sharepoint::OauthUrl).to receive(:new).and_return(double('OauthUrl', call: 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize'))
        get :oauth, controller_params(version: 'private')
        expect(response).to have_http_status(:found)
        expect(response).to redirect_to('https://login.microsoftonline.com/common/oauth2/v2.0/authorize')
      end
    end
  end
  describe 'GET #callback' do
    it 'calls the callback handler and redirect to respective url returned by callback handler' do
      allow(Account).to receive(:current).and_return(Account.current)
      callback_handler_double = double('CallbackHandler', call: nil, redirect_url: 'https://localhost.freshgenie.com/a/admin/marketplace/gallery/rd/a/federated/sharepoint/edit?auth=success')
      allow(Sharepoint::CallbackHandler).to receive(:new).and_return(callback_handler_double)
      get :callback, controller_params(version: 'private').merge(code: '0.AXEA2PtvIOIppEGaOyJJheqWQNGuEh', state: 12345)
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to('https://localhost.freshgenie.com/a/admin/marketplace/gallery/rd/a/federated/sharepoint/edit?auth=success')
    end
  end
  describe 'GET #index' do
    context 'when sharepoint feature is not enabled' do
      it 'returns forbidden' do
        disable_sharepoint
        log_in(@agent)
        get :index, controller_params(version: 'private')
        expect(response).to have_http_status(:forbidden)
        expect(JSON.parse(response.body)).to eq({'code'=>'feature_not_available', 'message'=>'feature_not_available'})
      end
    end
    context 'when sharepoint feature is enabled' do
      it 'returns the sharepoint connectors' do
        enable_sharepoint
        log_in(@agent)
        allow(Sharepoint::Connector).to receive(:all).and_return([integrated_resource_stub])
        get :index, controller_params(version: 'private')
        expect(response).to have_http_status(:ok)
        expected_response = {'sharepoint_connectors'=>[{'id'=>100, 'tenant_id'=>'206ffbd8-29e2-41a4-9a3b-224985ea9640', 'domain'=>'suryadavinci.sharepoint.com', 'site_ids'=>['https://suryadavinci.sharepoint.com/sites/test1']}]}
        expect(JSON.parse(response.body)).to eq(expected_response)
      end
    end
  end
  describe 'GET /sharepoint-connectors/:id/sites #sites' do
    context 'when sharepoint feature is not enabled' do
      it 'returns forbidden' do
        disable_sharepoint
        log_in(@agent)
        get :sites, controller_params(version: 'private', id: 1)
        expect(response).to have_http_status(:forbidden)
        expect(JSON.parse(response.body)).to eq({'code'=>'feature_not_available', 'message'=>'feature_not_available'})
      end
    end
    context 'when sharepoint feature is enabled' do
      it 'returns the sites list' do
        enable_sharepoint
        log_in(@agent)
        non_personal_sites = [{
          'identifier'=>'https://suryadavinci.sharepoint.com/sites/Policies',
          'url'=>'https://suryadavinci.sharepoint.com/sites/Policies',
          'display_name'=>'Policies'
         },
         {
           'identifier'=>'https://suryadavinci.sharepoint.com/sites/SolutionArticles',
           'url'=>'https://suryadavinci.sharepoint.com/sites/SolutionArticles',
           'display_name'=>'Solution Articles'
        }].map(&:with_indifferent_access)
        allow(Sharepoint::Connector).to receive(:new).with(id: '1').and_return(double('Connector', non_personal_sites: non_personal_sites, next_page_skip_token: nil))
        get :sites, controller_params(version: 'private', id: 1)
        expect(response).to have_http_status(:ok)
        expected_response = {'sites' => [{'id' => 'https://suryadavinci.sharepoint.com/sites/Policies', 'url' => 'https://suryadavinci.sharepoint.com/sites/Policies', 'display_name' => 'Policies', 'sharepoint_connector_id' => '1'}, {'id' => 'https://suryadavinci.sharepoint.com/sites/SolutionArticles', 'url' => 'https://suryadavinci.sharepoint.com/sites/SolutionArticles', 'display_name' => 'Solution Articles', 'sharepoint_connector_id' => '1'}], 'meta' => {'skip_token' => nil}}
        expect(JSON.parse(response.body)).to eq(expected_response)
      end
    end
  end
  describe 'GET /sharepoint-connectors/:id/sync-history #sync_history' do
    context 'when sharepoint feature is not enabled' do
      it 'returns forbidden' do
        disable_sharepoint
        log_in(@agent)
        get :sync_history, params: controller_params(version: 'private', id: 1)[:params]
        expect(response).to have_http_status(:forbidden)
        expect(JSON.parse(response.body)).to eq({'code'=>'feature_not_available', 'message'=>'feature_not_available'})
      end
    end
    context 'when sharepoint feature is enabled' do
      let(:res) { sync_history }
      let(:mock_connector) { double('Sharepoint::Connector') }
      before do
        log_in(@agent)
        enable_sharepoint
        allow(mock_connector).to receive(:sync_history).and_return(res['sync_history'])
        allow(mock_connector).to receive(:cached_sync_history).and_return(res['sync_history'])
        allow(mock_connector).to receive(:sync_history_with_processed_status).and_return(sync_history_status_updated)
        allow(Sharepoint::Connector).to receive(:new).with(id: '1').and_return(mock_connector)

      end
      context 'when mee_sharepoint_sync_logs? temp feature is disabled' do
        it 'returns the sync history' do
          get :sync_history, params: controller_params(version: 'private', id: 1)[:params]
          expect(response).to have_http_status(:ok)
          expect(JSON.parse(response.body)).to eq('sync_history' => res['sync_history'])
        end
      end
      context 'when mee_sharepoint_sync_logs? temp feature is enabled' do
        let(:current_account) { Account.current }
        before do
          allow(current_account).to receive(:mee_sharepoint_sync_logs?).and_return(true)
          allow(Account).to receive(:current).and_return(current_account)
        end
        context 'when sync failed for few documents' do
          it 'update status as partial success' do
            allow(mock_connector).to receive(:sync_history).and_return(sync_history_with_failed_records)
            get :sync_history, params: controller_params(version: 'private', id: 1)[:params]
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body).dig('sync_history').first['status']).to eq('PARTIALLY_SUCCEEDED')
          end
          it 'should have last_sync attribute in meta' do
            allow(mock_connector).to receive(:sync_history).and_return(sync_history_with_failed_records)
            get :sync_history, params: controller_params(version: 'private', id: 1)[:params]
            expect(response).to have_http_status(:ok)
            expect(JSON.parse(response.body).dig('meta', 'last_sync')).not_to eq(nil)
          end
        end
      end
    end
  end
  describe 'PUT /sharepoint-connectors/:id #update' do
    context 'when sharepoint feature is not enabled' do
      it 'returns forbidden' do
        disable_sharepoint
        log_in(@agent)
        put :update, construct_params( { id: 1, version: 'private' }, { site_ids: ['https://suryadavinci.sharepoint.com/sites/test1'] })
        expect(response).to have_http_status(:forbidden)
        expect(JSON.parse(response.body)).to eq({'code'=>'feature_not_available', 'message'=>'feature_not_available'})
      end
    end
    context 'when sharepoint feature is enabled' do
      context 'when sharepoint app is installed' do
        it 'calls the update api on sharepoint connector' do
          enable_sharepoint
          log_in(@agent)
          connector_double = integrated_resource_stub
          allow(connector_double).to receive(:update_datasource).and_return(true)
          allow(connector_double).to receive(:installed?).and_return(true)
          allow(Sharepoint::Connector).to receive(:new).with(id: '1').and_return(connector_double)
          put :update, construct_params( { id: 1, version: 'private' }, { site_ids: ['https://suryadavinci.sharepoint.com/sites/test1'] })
          expect(response).to have_http_status(:ok)
          expected_response = {"id"=>100, "tenant_id"=>"206ffbd8-29e2-41a4-9a3b-224985ea9640", "domain"=>"suryadavinci.sharepoint.com", "site_ids"=>["https://suryadavinci.sharepoint.com/sites/test1"]}
          expect(JSON.parse(response.body)).to eq(expected_response)
        end
      end
      context 'when sharepoint app is not installed' do
        it 'returns not_found' do
          enable_sharepoint
          log_in(@agent)
          connector_double = integrated_resource_stub
          allow(connector_double).to receive(:installed?).and_return(false)
          allow(Sharepoint::Connector).to receive(:new).with(id: '1').and_return(connector_double)
          put :update, construct_params( { id: 1, version: 'private' }, { site_ids: ['https://suryadavinci.sharepoint.com/sites/test1'] })
          expect(response).to have_http_status(:not_found)
        end
      end
    end
  end

  describe '#sync_details' do
    let(:connector) { double('Connector', sync_details: sync_details) }
    before do
      log_in(@agent)
      enable_sharepoint
    end

    it 'returns sync detail by id' do
      allow(Sharepoint::Connector).to receive(:new).with(id: '1').and_return(connector)
      get :sync_details, params: controller_params(version: 'private', id: 1, sync_id: 'dummy_sync_id')[:params]
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq(sync_details)
    end
  end
  describe '#export' do
    let(:connector) { double('connector') }
    let(:sync_id) { 'sync-789' }
    let(:export_handler) { instance_double(Sharepoint::Export::ExportHandler) }
    let(:expected_response) do
      {
        headers: {
          'Content-Type' => 'text/csv'
        },
        body: 'some csv data'
      }.with_indifferent_access
    end
    before do
      log_in(@agent)
      enable_sharepoint
      allow(Sharepoint::Connector).to receive(:new).with(id: '1').and_return(connector)
      allow(Sharepoint::Export::ExportHandler).to receive(:new)
                                                    .with({ connector: connector, sync_id: sync_id })
                                                    .and_return(export_handler)
      allow(export_handler).to receive(:call).and_return(expected_response)
      allow(controller).to receive(:render_data)
    end
    it 'calls ExportHandler with correct params' do
      get :export, params: controller_params(version: 'private', id: 1, sync_id: sync_id)[:params]
      expect(Sharepoint::Export::ExportHandler).to have_received(:new)
                                                     .with({ connector: connector, sync_id: sync_id })
    end

    it 'set no custom headers when headers are empty' do
      allow(export_handler).to receive(:call).and_return({ headers: nil, body: 'some csv data' })
      get :export, params: controller_params(version: 'private', id: 1, sync_id: sync_id)[:params]
      expect(response.headers['Content-Type']).to eq(nil)

    end

    it 'calls render_data with the response body' do
      get :export, params: controller_params(version: 'private', id: 1, sync_id: sync_id)[:params]
      expect(controller).to have_received(:render_data).with('some csv data')
    end
  end

  describe '#last_sync' do
    let(:connector_id) { '123' }
    let(:connector) { double('Sharepoint::Connector', id: connector_id) }
    let(:latest_record) { { 'start_time' => '2025-01-02T12:00:00Z', 'status' => 'success' } }
    before do
      log_in(@agent)
      enable_sharepoint
      allow(Sharepoint::Connector).to receive(:new).with(id: connector_id).and_return(connector)
    end
    context 'when sync history exists' do
      before do
        allow(connector).to receive(:cached_sync_history).and_return(sync_history_with_empty_records)
        allow(controller).to receive(:sharepoint_connector).and_return(connector)
      end

      it 'returns a hash containing the latest sync record after sorting by start_time' do
        expected_output = { last_sync: sync_history_with_empty_records.first }
        expect(controller.send(:last_sync)).to eq(expected_output)
      end
    end
    context 'when sync history is nil' do
      before do
        allow(connector).to receive(:cached_sync_history).and_return(nil)
        allow(controller).to receive(:sharepoint_connector).and_return(connector)
      end

      it 'returns a hash where last_sync is nil' do
        expect(controller.send(:last_sync)).to eq({ last_sync: nil })
      end
    end
  end
end
