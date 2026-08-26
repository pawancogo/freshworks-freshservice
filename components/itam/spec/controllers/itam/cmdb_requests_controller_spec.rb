# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Itam::CmdbRequestsController, type: :controller do
  routes { Itam::Engine.routes }
  before do
    setup
    stub_private_api
    @account.enable_itam_powered_from_device42!
  end

  it 'returns 404 when itam_powered_from_device42 is disabled' do
    allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(false)
    delete :destroy, params: { id: 1 }
    expect(response).to have_http_status(404)
  end

  it 'allows deleting cmdb request and returns 204 when the itam_powered_from_device42 flag is enabled' do
    allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
    stub_request(:get, "#{Itam::ITAM_CONFIG['endpoint']}#{Itam::AuthGateway::Device42Core::Constants::ENDPOINTS[:config_items]}")
      .with(query: hash_including({'devices' => '9',  'page' => '1', 'per_page' => '1000' }))
      .to_return(
        status: 200,
        body: { 'assets': [
          { 'asset_id': 1, 'name': 'asset 1', 'impact': 3 },
          { 'asset_id': 2, 'name': 'asset 1', 'impact': 2 }
        ], 'resources': [], 'devices': [{ 'device_id': 9, 'name': 'device9', 'impact': 3 },], 'businessapps': [] }.to_json,
        headers: { 'Content-Type' => 'application/json' }
      )
    req = @account.cmdb_requests.create!(requestable: @account.change_templates.create!(name: 'Test', template_type: Itil::FormTemplate::PARENT_TEMPLATES[:change]), item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices], item_id: 9)
    delete :destroy, params: { id: req.id }
    expect(response).to have_http_status(204)
    expect(@account.cmdb_requests.find_by(id: req.id)).to be_nil
  end

  it 'returns 400 for invalid id' do
    allow_any_instance_of(Account).to receive(:itam_powered_from_device42?).and_return(true)
    delete :destroy, params: { id: 9999 }
    expect(response).to have_http_status(400), -> { "status=#{response.status} body=#{response.body}" }
  end
end
