# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Ticket::AssetAvailabilityConcern do
  let(:controller_class) do
    Class.new(ActionController::API) do
      include Ticket::AssetAvailabilityConcern
    end
  end

  let(:controller_instance) { controller_class.new }
  let(:default_params) do
    {
      'controller' => 'ticket/requested_items',
      'action' => 'availability',
      'from_date' => '2024-10-17T04:00:00.000Z',
      'to_date' => '2024-10-22T04:00:00.000Z',
      'location_id' => '1'
    }
  end

  before_all do
    @account = Account.current
    @item = @account.catalog_items.active.first
  end

  shared_context 'setup controller' do
    before do
      allow(controller_instance).to receive(:params).and_return(default_params)
      allow(controller_instance).to receive(:render)
      controller_instance.instance_variable_set(:@item, @item)
    end
  end

  shared_examples 'asset availability tests' do
    context 'when asset_scope returns no data' do
      before do
        allow(@item).to receive(:asset_scope).and_return(double(pluck: []))
        d42_ci_response = { devices: [] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
      end

      it 'sets availability to false' do
        controller_instance.send(:load_selected_assets)
        controller_instance.send(:selected_assets_available?)
        expect(controller_instance.instance_variable_get(:@response_data)).to eq({ availability: false })
      end
    end

    context 'when asset_scope returns data' do
      let(:asset_ids) { [1, 2, 3] }

      before do
        allow(@item).to receive(:fulfillment_option_configured?).and_return(true)
        allow(@item).to receive(:asset_scope).and_return(double(pluck: asset_ids))
        d42_ci_response = { devices: [ { device_id: 1 }, { device_id: 2 }, { device_id: 3 } ] }
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
        devices_reader = instance_double(Itam::Services::Cmdb::DevicesReader, list: asset_ids)
        allow(Itam::Services::Cmdb::DevicesReader).to receive(:new).and_return(devices_reader)
        User.first.make_current
      end

      it 'loads the selected assets correctly' do
        controller_instance.send(:load_selected_assets)
        controller_instance.send(:selected_assets_available?)
        expect(controller_instance.instance_variable_get(:@selected_assets)).to eq(asset_ids)
      end
    end
  end

  describe '#load_selected_assets' do
    include_context 'setup controller'

    context 'when itam_powered_from_device42 flag is disabled' do
      include_examples 'asset availability tests'
    end

    context 'when itam_powered_from_device42 flag is enabled' do
      before_all do
        Account.current.enable_itam_powered_from_device42!
      end

      after(:all) do
        Account.current.clear_itam_powered_from_device42!
      end

      include_examples 'asset availability tests'
    end
  end
end
