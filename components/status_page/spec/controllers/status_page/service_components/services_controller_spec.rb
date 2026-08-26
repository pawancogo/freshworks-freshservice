# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe StatusPage::ServiceComponents::ServicesController, type: :controller do
  include StatusPage::ConfigsHelper

  let(:controller_instance) { described_class.new }
  let(:mock_user) { double('user', id: 123) }
  let(:mock_status_page) { { domain: 'test.status.com' } }
  let(:empty_response) { { service_components: { ids: [] } } }

  describe '#publishable_services' do
    before do
      allow(controller_instance).to receive(:current_user).and_return(mock_user)
      allow(controller_instance).to receive(:status_page_host).and_return('test.status.com')
      allow(controller_instance).to receive(:service_component_identifiers).and_return([])
      allow(controller_instance).to receive(:render_data).and_return(true)  # Return truthy value for early return logic
    end

    context 'with empty service component identifiers' do
      it 'should render empty response and return early' do
        expect(controller_instance).to receive(:render_data).with(empty_response, status: 200).and_return(true)

        # Ensure that ProxyService is never instantiated when returning early
        expect(StatusPage::ProxyService).not_to receive(:new)

        controller_instance.publishable_services
      end
    end

    context 'with service component identifiers present' do
      before do
        allow(controller_instance).to receive(:service_component_identifiers).and_return(%w[service_1 service_2])
        allow(controller_instance).to receive(:payload_data).and_return({})
      end

      it 'should call proxy service when identifiers present' do
        mock_response = double('response', body: { service_components: { ids: [] } }.to_json, code: 200)
        expect_any_instance_of(StatusPage::ProxyService).to receive(:perform).and_return(mock_response)

        expect(controller_instance).to receive(:render_data).with({ 'service_components' => { 'ids' => [] } }, status: 200)

        controller_instance.publishable_services
      end

      it 'should use correct proxy service parameters' do
        mock_payload = { service_components: %w[service_1 service_2] }
        expect(controller_instance).to receive(:payload_data).and_return(mock_payload)

        mock_response = double('response', body: { service_components: { ids: [] } }.to_json, code: 200)
        expect(StatusPage::ProxyService).to receive(:new).with(
          mock_payload,
          StatusPage::Constants::ENDPOINTS[:service_intersection][:collection],
          :POST,
          { host: 'test.status.com', run_as_user: 123 }
        ).and_return(double('proxy', perform: mock_response))

        expect(controller_instance).to receive(:render_data).with({ 'service_components' => { 'ids' => [] } }, status: 200)

        controller_instance.publishable_services
      end
    end
  end
  describe 'private method structure' do
    describe '#service_component_identifiers' do
      it 'should return empty array as default implementation' do
        expect(controller_instance.send(:service_component_identifiers)).to eq([])
      end

      it 'should be a private method' do
        expect(controller_instance.private_methods).to include(:service_component_identifiers)
      end
    end

    describe '#publishable_services_endpoint' do
      it 'should be a private method' do
        expect(controller_instance.private_methods).to include(:publishable_services_endpoint)
      end

      it 'should return correct endpoint path' do
        expected_endpoint = StatusPage::Constants::ENDPOINTS[:service_intersection][:collection]
        expect(controller_instance.send(:publishable_services_endpoint)).to eq(expected_endpoint)
      end
    end

    describe '#empty_response' do
      it 'should be a private method' do
        expect(controller_instance.private_methods).to include(:empty_response)
      end

      it 'should return correct response structure' do
        allow(controller_instance).to receive(:service_component_identifiers).and_return([])
        expected_response = empty_response
        expect(controller_instance.send(:empty_response)).to eq(expected_response)
      end

      it 'should use service_component_identifiers result' do
        allow(controller_instance).to receive(:service_component_identifiers).and_return([1, 2])
        expected_response = { service_components: { ids: [1, 2] } }
        expect(controller_instance.send(:empty_response)).to eq(expected_response)
      end
    end

    describe '#payload_data' do
      it 'should be a private method' do
        expect(controller_instance.private_methods).to include(:payload_data)
      end

      it 'should return hash with service_ids' do
        allow(controller_instance).to receive(:service_component_identifiers).and_return([1, 2])

        result = controller_instance.send(:payload_data)

        expect(result).to eq({
          service_ids: [1, 2]
        })
      end
    end
  end
end
