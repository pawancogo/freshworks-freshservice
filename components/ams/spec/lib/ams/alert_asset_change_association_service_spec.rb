# frozen_string_literal: true

require_relative '../../spec_helper'

describe ::Ams::AlertAssetChangeAssociationService, type: :helper do
  include Cmdb::CmdbTestHelper

  let(:primary_ws) { Workspace.primary_workspace }
  let(:services) { create_config_item_list(2, { workspace_id: primary_ws.display_id, ci_type_id: Cmdb::CiType.services.id }) }
  let(:impacted_assets) do
    services.each_with_object([]) do |service, array|
      array << { asset_id: service.id, display_id: service.display_id, display_name: service.name }
    end
  end
  let(:resource_asset_id) { Faker::Number.number }
  let(:alert_id) { Faker::Number.number }
  let(:input_payload) { { alert_id: alert_id, impacted_assets: impacted_assets, resource_asset_id: resource_asset_id } }
  let(:proxy_url) { "/api/_/ams/channel/alerts/#{alert_id}/alert-assets" }
  let(:proxy_payload) { { asset_id: resource_asset_id, associated_changes: [], impacted_assets: impacted_assets } }
  let(:proxy_http_method) { :POST }

  before do
    @account.make_current
    @account.reload
    allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(OpenStruct.new(status: 201, body: {}))
  end

  context 'with valid parameters' do
    it 'successfully makes call to AMS' do
      expect(Ams::ProxyService).to receive(:new).with(proxy_payload, proxy_url, proxy_http_method).and_call_original
      response = described_class.new(input_payload).call
      expect(response.status).to eq(201)
    end
  end
end
