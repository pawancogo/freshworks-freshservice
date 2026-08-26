# frozen_string_literal: true

require 'rspec'
require 'spec_helper'
RSpec.describe WorkspaceService::ClientsService do

  context 'transform payload' do

    it "transform payload to rails required db format" do
      params = { name: "name", description: "description", state: "active", metadata: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" }, location: { name: "LocationName", contact_name: "locationContactName", email: "email@xyz.location.com", phone: "12345678", address: { line1: "123 Main St", city: "Anytown", state: "CA", zip: "12345", country: "US" } } } }
      service = WorkspaceService::ClientsService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { name: "name", description: "description", state: "active", template_type: 1, primary: false, restricted: false, workspace_strategy_attributes: { strategy_type: 2, meta_data: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" } }, location_attributes: { name: "LocationName", contact_name: "locationContactName", email: "email@xyz.location.com", phone: "12345678", address_attributes: { line1: "123 Main St", city: "Anytown", state: "CA", zip: "12345", country: "US" } } } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "transform payload to rails required db format for primary workspace update" do
      params = { name: "name", description: "description", state: "active", metadata: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" }, location: { name: "LocationName", contact_name: "locationContactName", email: "email@xyz.location.com", phone: "12345678", address: { line1: "123 Main St", city: "Anytown", state: "CA", zip: "12345", country: "US" } } } }
      service = WorkspaceService::ClientsService.new
      actual_hash = service.transform_params(params, "update", Workspace.primary_workspace)
      expected_hash = { name: "name", description: "description", state: "active", template_type: 1, primary: true, restricted: false, workspace_strategy_attributes: { strategy_type: 2, meta_data: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" } }, location_attributes: { name: "LocationName", contact_name: "locationContactName", email: "email@xyz.location.com", phone: "12345678", address_attributes: { line1: "123 Main St", city: "Anytown", state: "CA", zip: "12345", country: "US" } } } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "when address passed empty, transform must remove the key explicitly" do
      params = { name: "name", description: "description", state: "active", metadata: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" }, location: { name: "LocationName", contact_name: "locationContactName", email: "email@xyz.location.com", phone: "12345678", address: {} } } }
      service = WorkspaceService::ClientsService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { name: "name", description: "description", state: "active", template_type: 1, primary: false, restricted: false, workspace_strategy_attributes: { strategy_type: 2, meta_data: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" } }, location_attributes: { name: "LocationName", contact_name: "locationContactName", email: "email@xyz.location.com", phone: "12345678" } } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "should not fail when location is empty" do
      params = { name: "name", description: "description", state: "active", metadata: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" } } }
      service = WorkspaceService::ClientsService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { name: "name", description: "description", state: "active", template_type: 1, primary: false, restricted: false, workspace_strategy_attributes: { strategy_type: 2, meta_data: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" } } } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "should not fail when location details are not present" do
      params = { name: "name", description: "description", state: "active", metadata: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" }, location: {} } }
      service = WorkspaceService::ClientsService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { name: "name", description: "description", state: "active", template_type: 1, primary: false, restricted: false, workspace_strategy_attributes: { strategy_type: 2, meta_data: { primary_contact: { first_name: "pcFirstName", last_name: "pcLastName", phone: "12345678", email: "email@xyz.com" } }, location_attributes: {} } }
      expect(actual_hash).to eql(expected_hash)
    end

    it "should not fail when metadata is empty" do
      params = { name: "name", description: "description", state: "active", metadata: {} }
      service = WorkspaceService::ClientsService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { name: "name", description: "description", state: "active", template_type: 1, primary: false, restricted: false, workspace_strategy_attributes: { strategy_type: 2, meta_data: {} } }
      expect(actual_hash).to eql(expected_hash)
    end

    # Re-evaluate this spec once as there could be change in validation behaviour for next release
    it "should  not fail when  metadata is nil" do
      params = { name: "name", description: "description", state: "active", metadata: nil }
      service = WorkspaceService::ClientsService.new
      actual_hash = service.transform_params(params, "create")
      expected_hash = { name: "name", description: "description", state: "active", metadata: nil, template_type: 1, primary: false, restricted: false, workspace_strategy_attributes: { strategy_type: 2 } }
      expect(actual_hash).to eql(expected_hash)
    end
  end

  describe '#fetch_view', account_mode: :msp do
    let(:service) { WorkspaceService::ClientsService.new }

    context 'when private_api' do
      before do
        allow(Current).to receive(:private_api?).and_return(true)
      end

      it 'returns :api_client for private API calls' do
        expect(service.fetch_view).to eq(:api_client)
      end

      it 'returns :api_client for private API calls with export false' do
        expect(service.fetch_view(export: false)).to eq(:api_client)
      end

      it 'returns :api_client for private API calls with export true' do
        expect(service.fetch_view(export: true)).to eq(:api_client)
      end

      it 'handles nil for private_api?' do
        allow(Current).to receive(:private_api?).and_return(nil)

        expect(service.fetch_view).to eq(:public_api_v2)
        expect(service.fetch_view(export: true)).to eq(:api_client)
      end
    end

    context 'when public API / Export' do
      before do
        allow(Current).to receive(:private_api?).and_return(false)
      end

      it 'returns :public_api_v2 for public API calls without export' do
        expect(service.fetch_view).to eq(:public_api_v2)
      end

      it 'returns :public_api_v2 for public API calls with export false' do
        expect(service.fetch_view(export: false)).to eq(:public_api_v2)
      end

      it 'returns :api_client for public API calls with export true' do
        expect(service.fetch_view(export: true)).to eq(:api_client)
      end
    end
  end
end
