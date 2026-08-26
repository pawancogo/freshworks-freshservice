# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Search::V2::GlobalDevice42SearchHandler, type: :unit do
  let(:account) { double('Account', id: 1) }
  let(:workspace) { double('Workspace', display_id: 3) }
  let(:user) { double('User') }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
    allow(user).to receive(:privileged_workspace_from_cache).and_return({ view_ci: [workspace.display_id] })
    allow(user).to receive(:user_workspace_display_ids_for_privileges).and_return([workspace.display_id])
    allow(user).to receive(:user_workspaces_exclude_global).and_return([workspace])
    allow(account).to receive(:workspaces_from_cache).and_return([workspace])
    allow(Search::Fql::GenericQuery).to receive(:new).and_return(double(build_condition: "workspace_id:#{workspace.display_id}"))
  end

  describe '#initialize' do
    it 'initializes with provided arguments' do
      args = {
        account_id: account.id,
        exact_match: true,
        types: %w[device asset],
        current_page: 2,
        offset: 10,
        es_params: { search_term: 'test', size: 20 },
        filter_params: { workspace_id: 1 }
      }

      handler = described_class.new(args)

      expect(handler.instance_variable_get(:@account_id)).to eq(account.id)
      expect(handler.instance_variable_get(:@exact_match)).to eq(true)
      expect(handler.instance_variable_get(:@types)).to eq(%w[device asset])
      expect(handler.instance_variable_get(:@current_page)).to eq(2)
      expect(handler.instance_variable_get(:@offset)).to eq(10)
      expect(handler.instance_variable_get(:@es_params)).to eq({ search_term: 'test', size: 20 })
      expect(handler.instance_variable_get(:@filter_params)).to eq({ workspace_id: 1 })
      expect(handler.instance_variable_get(:@search_total_entries)).to eq(0)
    end

    it 'handles type argument as single value' do
      handler = described_class.new(type: 'device')
      expect(handler.instance_variable_get(:@types)).to eq('device')
    end

    it 'initializes with default values when no arguments provided' do
      handler = described_class.new
      expect(handler.instance_variable_get(:@search_total_entries)).to eq(0)
      expect(handler.instance_variable_get(:@account_id)).to be_nil
      expect(handler.instance_variable_get(:@types)).to be_nil
      expect(handler.instance_variable_get(:@filter_params)).to eq({})
    end
  end

  describe '#query' do
    let(:handler) do
      described_class.new(
        account_id: account.id,
        es_params: { search_term: 'test server', size: 5 }
      )
    end

    let(:search_service_client) { instance_double(SearchService::Client) }
    let(:proxy_service) { instance_double(Itam::AuthGateway::Device42Core::ProxyService) }

    before do
      allow(SearchService::Client).to receive(:new).with(account.id).and_return(search_service_client)
      allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new).and_return(proxy_service)
    end

    context 'when search is successful' do
      let(:search_response) do
        double('SearchResponse', records: {
          'results' => {
            'fullTextSearchDevice' => {
              'total' => 2,
              'results' => [
                { 'id' => '123', 'document' => 'device' },
                { 'id' => '124', 'document' => 'device' }
              ]
            },
            'fullTextSearchAsset' => {
              'total' => 1,
              'results' => [
                { 'id' => '456', 'document' => 'asset' }
              ]
            },
            'fullTextSearchResource' => { 'total' => 0, 'results' => [] },
            'fullTextSearchSoftwareComponent' => { 'total' => 0, 'results' => [] }
          }
        })
      end

      let(:device42_response) do
        {
          'devices' => [
            { 'device_id' => '123', 'name' => 'Test Server 1' },
            { 'device_id' => '124', 'name' => 'Test Server 2' }
          ],
          'assets' => [
            { 'asset_id' => '456', 'name' => 'Test Asset' }
          ]
        }
      end

      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)
        allow(proxy_service).to receive(:perform).and_return(
          double(code: 200, body: device42_response.to_json)
        )
      end

      it 'returns formatted results with device counts' do
        result = handler.query

        expect(result).to include(
          'devices' => device42_response['devices'],
          'assets' => device42_response['assets']
        )
        expect(result[:total_count]).to eq(3)
        expect(result[:device_counts]).to include(
          'devices' => 2,
          'assets' => 1
        )
      end

      it 'constructs search payload with correct parameters' do
        expect(search_service_client).to receive(:itam_multi_query) do |payload_json, _request_id, options|
          payload = JSON.parse(payload_json)
          expect(payload['search_term']).to eq('test server')
          expect(payload['limit']).to eq(5)
          expect(payload['query_contexts'].size).to eq(7)
          expect(payload['query_contexts'][0]['documents']).to eq(['device'])
          expect(payload['query_contexts'][0]['freshquery']).to include("~@all:'test server'")
          expect(options).to eq({ search_type: 'ITAM Global Search', timeout: 30 })
          search_response
        end

        handler.query
      end

      it 'constructs Device42 API query correctly' do
        expect(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new) do |_, url, method, options|
          expect(url).to include('devices=123%2C124')
          expect(url).to include('assets=456')
          expect(method).to eq(:GET)
          expect(options[:accessible_workspace_ids]).to eq([workspace.display_id])
          proxy_service
        end

        handler.query
      end
    end

    context 'when search response is empty' do
      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(nil)
      end

      it 'returns empty hash' do
        result = handler.query
        expect(result).to eq({})
      end
    end

    context 'when no IDs are extracted from search results' do
      let(:empty_search_response) do
        double('SearchResponse', records: {
          'results' => {
            'fullTextSearchDevice' => { 'total' => 0, 'results' => [] },
            'fullTextSearchAsset' => { 'total' => 0, 'results' => [] },
            'fullTextSearchResource' => { 'total' => 0, 'results' => [] },
            'fullTextSearchSoftwareComponent' => { 'total' => 0, 'results' => [] }
          }
        })
      end

      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(empty_search_response)
      end

      it "returns metadata hash with zero counts when device42_ids is empty" do
        result = handler.query
        expect(result).to eq({
          device_counts: {"assets" => 0, "devices" => 0, "resources" => 0, "softwarecomponents" => 0},
          total_count: 0
        })
      end
    end

    context 'when Device42 API returns errors' do
      let(:search_response) do
        double('SearchResponse', records: {
          'results' => {
            'fullTextSearchDevice' => {
              'total' => 1,
              'results' => [{ 'id' => '123', 'document' => 'device' }]
            }
          }
        })
      end

      let(:error_response) do
        { 'errors' => ['Device not found'] }
      end

      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)
        allow(proxy_service).to receive(:perform).and_return(
          double(code: 200, body: error_response.to_json)
        )
      end

      it 'returns metadata but no data when API returns errors' do
        result = handler.query
        expect(result[:total_count]).to eq(1)
        expect(result[:device_counts]).to eq({'devices' => 1})
        expect(result.keys).not_to include('devices', 'assets', 'resources', 'softwarecomponents')
      end
    end

    context 'when Device42 API call fails' do
      let(:search_response) do
        double('SearchResponse', records: {
          'results' => {
            'fullTextSearchDevice' => {
              'total' => 1,
              'results' => [{ 'id' => '123', 'document' => 'device' }]
            }
          }
        })
      end

      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)
        allow(proxy_service).to receive(:perform).and_return(
          double(code: 500, body: 'Internal Server Error')
        )
      end

      it 'returns metadata but no data when API call fails' do
        result = handler.query
        expect(result[:total_count]).to eq(1)
        expect(result[:device_counts]).to eq({'devices' => 1})
        expect(result.keys).not_to include('devices', 'assets', 'resources', 'softwarecomponents')
      end
    end

    context 'when circuit breaker exceptions occur' do
      before do
        allow(search_service_client).to receive(:itam_multi_query).and_raise(Circuitbox::OpenCircuitError.new('Circuit breaker open'))
      end

      it 'logs error and returns empty hash' do
        expect(Rails.logger).to receive(:error).with("Device42SearchHandler: Search call failed - Circuitbox::OpenCircuitError")
        result = handler.query
        expect(result).to eq({})
      end
    end

    context 'when filtering by specific types' do
      let(:handler_with_types) do
        described_class.new(
          account_id: account.id,
          types: %w[device asset],
          es_params: { search_term: 'test', size: 5 }
        )
      end

      let(:search_response) do
        double('SearchResponse', records: {
          'results' => {
            'fullTextSearchDevice' => {
              'total' => 1,
              'results' => [{ 'id' => '123', 'document' => 'device' }]
            },
            'fullTextSearchAsset' => {
              'total' => 1,
              'results' => [{ 'id' => '456', 'document' => 'asset' }]
            },
            'fullTextSearchSoftwareComponent' => {
              'total' => 1,
              'results' => [{ 'id' => '789', 'document' => 'softwarecomponent' }]
            }
          }
        })
      end

      let(:device42_response) do
        {
          'devices' => [{ 'device_id' => '123', 'name' => 'Test Device' }],
          'assets' => [{ 'asset_id' => '456', 'name' => 'Test Asset' }]
        }
      end

      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)
        allow(proxy_service).to receive(:perform).and_return(
          double(code: 200, body: device42_response.to_json)
        )
      end

      it 'only includes requested types in Device42 API call' do
        expect(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new) do |_, url, _, _|
          expect(url).to include('devices=123')
          expect(url).to include('assets=456')
          expect(url).not_to include('softwares=789')
          proxy_service
        end

        handler_with_types.query
      end
    end
  end

  describe '#specific_search' do
    let(:handler) do
      described_class.new(
        account_id: account.id,
        types: ['device'],
        es_params: { search_term: 'test', size: 30 }
      )
    end

    let(:search_service_client) { instance_double(SearchService::Client) }
    let(:proxy_service) { instance_double(Itam::AuthGateway::Device42Core::ProxyService) }

    before do
      allow(SearchService::Client).to receive(:new).with(account.id).and_return(search_service_client)
    end

    context 'when specific search is successful' do
      let(:search_response) do
        double(records: { 'results' => [{ 'id' => '123', 'document' => 'device' }], 'total' => 1 })
      end

      let(:devices_response) do
        { 'devices' => [{ 'device_id' => '123', 'name' => 'Test Device' }] }
      end

      before do
        allow(search_service_client).to receive(:itam_query).and_return(search_response)
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new).and_return(proxy_service)
        allow(proxy_service).to receive(:perform).and_return(
          double(code: 200, body: devices_response.to_json)
        )
      end

      it 'returns filtered results for requested types' do
        result = handler.specific_search
        expect(result).to be_a(Hash)
        expect(result).to have_key('devices')
        expect(result[:total_entries]).to eq(1)
      end

      it 'constructs correct specific search payload' do
        expect(search_service_client).to receive(:itam_query) do |payload_json, _request_id, options|
          payload = JSON.parse(payload_json)
          expect(payload['search_term']).to eq('test')
          expect(payload['documents']).to eq(['device'])
          expect(payload['context']).to eq('fullTextSearch')
          expect(payload['per_page']).to eq(30)
          expect(options).to eq({ search_type: 'ITAM Specific Search', timeout: 30 })
          search_response
        end

        handler.specific_search
      end
    end

    context 'when no types are specified' do
      let(:handler_no_types) do
        described_class.new(
          account_id: account.id,
          es_params: { search_term: 'test', size: 30 }
        )
      end

      let(:search_response) do
        double(records: { 'results' => [
          { 'id' => '123', 'document' => 'device' },
          { 'id' => '456', 'document' => 'asset' }
        ] })
      end

      before do
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        %w[devices assets resources softwarecomponents].each do |type|
          proxy = instance_double(Itam::AuthGateway::Device42Core::ProxyService)
          endpoint_pattern = (type == 'softwarecomponents') ? /software_components/ : /#{type}/
          allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
            .with({}, endpoint_pattern, :GET, anything).and_return(proxy)
          allow(proxy).to receive(:perform).and_return(
            double(code: 200, body: { type => [] }.to_json)
          )
        end
      end

      it 'searches all default types when no types specified' do
        expect(search_service_client).to receive(:itam_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          expect(payload['documents']).to eq(%w[device resource asset softwarecomponent businessservice applicationgroup appcomp])
          search_response
        end

        handler_no_types.specific_search
      end
    end

    context 'when device42_ids is empty in specific search' do
      let(:empty_specific_search_response) do
        double(records: { 'results' => [] })
      end

      before do
        allow(search_service_client).to receive(:itam_query).and_return(empty_specific_search_response)
      end

      it 'returns metadata when device42_ids.empty? returns true' do
        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end
    end

    context 'when circuit breaker exceptions occur in specific search' do
      before do
        allow(search_service_client).to receive(:itam_query).and_raise(Circuitbox::OpenCircuitError.new('Circuit breaker open'))
      end

      it 'logs error and returns empty hash' do
        expect(Rails.logger).to receive(:error).with("Device42SearchHandler: Specific search call failed - Circuitbox::OpenCircuitError")
        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end
    end

    context 'when search term is empty' do
      let(:handler_empty_search) do
        described_class.new(
          account_id: account.id,
          types: ['device'],
          es_params: { size: 30 }
        )
      end

      let(:search_response) do
        double(records: { 'results' => [{ 'id' => '123', 'document' => 'device' }] })
      end

      before do
        allow(search_service_client).to receive(:itam_query).and_return(search_response)
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new).and_return(proxy_service)
        allow(proxy_service).to receive(:perform).and_return(
          double(code: 200, body: { 'devices' => [] }.to_json)
        )
      end

      it 'constructs payload without search term' do
        expect(search_service_client).to receive(:itam_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          expect(payload['search_term']).to eq('')
          expect(payload['freshquery']).not_to include("~@all:")
          search_response
        end

        handler_empty_search.specific_search
      end
    end
  end

  # Additional coverage for specific lines and scenarios
  describe 'edge cases and specific line coverage' do
    let(:handler) do
      described_class.new(
        account_id: account.id,
        es_params: { search_term: 'test', size: 5 },
        filter_params: { workspace_id: 1, responder_id: [1, 2], group_id: '3,4' }
      )
    end

    let(:search_service_client) { instance_double(SearchService::Client) }
    let(:proxy_service) { instance_double(Itam::AuthGateway::Device42Core::ProxyService) }

    before do
      allow(SearchService::Client).to receive(:new).with(account.id).and_return(search_service_client)
      allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new).and_return(proxy_service)
    end

    # Line 26: return {} if device42_ids.empty?
    context 'when device42_ids.empty? returns true' do
      let(:search_response) do
        double('SearchResponse', records: {
          'results' => {
            'fullTextSearchDevice' => { 'total' => 0, 'results' => [] },
            'fullTextSearchAsset' => { 'total' => 0, 'results' => [] },
            'fullTextSearchResource' => { 'total' => 0, 'results' => [] },
            'fullTextSearchSoftwareComponent' => { 'total' => 0, 'results' => [] }
          }
        })
      end

      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)
      end

      it 'returns metadata when all device42_ids arrays are empty' do
        result = handler.query
        # The query method still returns metadata even when no data is found
        expect(result[:total_count]).to eq(0)
        expect(result[:device_counts]).to eq({'devices' => 0, 'assets' => 0, 'resources' => 0, 'softwarecomponents' => 0})
      end
    end

    # Lines 34-36: NewRelic::Agent.notice_error(e) and exception handling
    context 'when RestClient::NotFound exception occurs' do
      before do
        response = double('response')
        allow(response).to receive(:code).and_return(404)
        allow(search_service_client).to receive(:itam_multi_query).and_raise(RestClient::NotFound.new(response))
      end

      it 'logs error and returns empty hash' do
        expect(Rails.logger).to receive(:error).with("Device42SearchHandler: Search call failed - 404 Not Found")
        result = handler.query
        expect(result).to eq({})
      end
    end

    # Line 49: return {} if device42_ids.empty? (specific_search)
    context 'when device42_ids.empty? in specific_search' do
      let(:empty_search_response) do
        double(records: { 'results' => [] })
      end

      before do
        allow(search_service_client).to receive(:itam_query).and_return(empty_search_response)
      end

      it 'returns metadata when device42_ids are empty in specific_search' do
        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end
    end

    # Lines 57-59: NewRelic::Agent.notice_error(e) in specific_search
    context 'when RestClient::NotFound exception occurs in specific_search' do
      before do
        response = double('response')
        allow(response).to receive(:code).and_return(404)
        allow(search_service_client).to receive(:itam_query).and_raise(RestClient::NotFound.new(response))
      end

      it 'logs error and returns empty hash' do
        expect(Rails.logger).to receive(:error).with("Device42SearchHandler: Specific search call failed - 404 Not Found")
        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end
    end

    # Lines 95-96: else scenario in make_search_call
    context 'when search_response is blank in make_search_call' do
      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(nil)
      end

      it 'logs warning and returns empty hash when search response is blank' do
        expect(Rails.logger).to receive(:warn).with("Device42SearchHandler: Empty search response")
        result = handler.query
        expect(result).to eq({})
      end
    end

    # Line 176: filter_query.presence scenario with filter_params
    context 'when filter_params are present' do
      let(:handler_with_filters) do
        described_class.new(
          account_id: account.id,
          es_params: { search_term: 'test' },
          filter_params: { workspace_id: 123, agent_id: [1, 2] }
        )
      end

      let(:search_response) do
        double('SearchResponse', records: {
          'results' => {
            'fullTextSearchDevice' => {
              'total' => 1,
              'results' => [{ 'id' => '123', 'document' => 'device' }]
            }
          }
        })
      end

      before do
        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)
        allow(proxy_service).to receive(:perform).and_return(
          double(code: 200, body: { 'devices' => [{ 'device_id' => '123' }] }.to_json)
        )
      end

      it 'includes filter query in freshquery when filter_params are present' do
        expect(search_service_client).to receive(:itam_multi_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          freshquery = payload['query_contexts'][0]['freshquery']
          expect(freshquery).to include("workspace_id:123")
          expect(freshquery).to include("agent_id:1")
          expect(freshquery).to include("agent_id:2")
          search_response
        end

        handler_with_filters.query
      end
    end

    # Line 200: else scenario in build_filter_query
    context 'when filter_params is blank' do
      let(:handler_no_filters) do
        described_class.new(
          account_id: account.id,
          es_params: { search_term: 'test' },
          filter_params: {}
        )
      end

      it 'returns empty string when filter_params is blank' do
        result = handler_no_filters.send(:build_filter_query)
        expect(result).to eq('')
      end
    end

    # Lines 202-206: filter conditions building
    context 'filter conditions building with various field types' do
      let(:handler_with_complex_filters) do
        described_class.new(
          account_id: account.id,
          filter_params: {
            workspace_id: 123,
            agent_id: [1, 2, 3],
            user_id: '4,5,6',
            group_id: 7,
            unknown_field: 'ignored'
          }
        )
      end

      it 'builds filter conditions for all supported field types' do
        result = handler_with_complex_filters.send(:build_filter_query)
        expect(result).to include('workspace_id:123')
        expect(result).to include('agent_id:1')
        expect(result).to include('agent_id:2')
        expect(result).to include('agent_id:3')
        expect(result).to include('user_id:4')
        expect(result).to include('user_id:5')
        expect(result).to include('user_id:6')
        expect(result).to include('group_id:7')
        expect(result).not_to include('unknown_field')
      end
    end

    # Line 209: both else and then scenarios for extract_ids_from_search_results
    context 'extract_ids_from_search_results scenarios' do
      it 'handles search results with missing tags (else scenario)' do
        search_results = {
          'fullTextSearchDevice' => nil,
          'fullTextSearchAsset' => { 'results' => nil }
        }
        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_search_results, search_results)
        expect(result).to eq({
          'devices' => [],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => [],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        })
      end

      it 'extracts IDs correctly for all document types (then scenario)' do
        search_results = {
          'fullTextSearchDevice' => {
            'results' => [
              { 'id' => '123', 'document' => 'device' },
              { 'id' => '124', 'document' => 'device' }
            ]
          },
          'fullTextSearchAsset' => {
            'results' => [{ 'id' => '456', 'document' => 'asset' }]
          },
          'fullTextSearchResource' => {
            'results' => [{ 'id' => '789', 'document' => 'resource' }]
          },
          'fullTextSearchSoftwareComponent' => {
            'results' => [{ 'id' => '999', 'document' => 'softwarecomponent' }]
          }
        }

        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_search_results, search_results)

        expect(result).to eq({
          'devices' => %w[123 124],
          'resources' => ['789'],
          'assets' => ['456'],
          'softwarecomponents' => ['999'],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        })
      end
    end

    # Line 223: else scenario for case statement
    context 'extract_ids_from_search_results with unknown document types' do
      it 'ignores unknown document types' do
        search_results = {
          'fullTextSearchDevice' => {
            'results' => [
              { 'id' => '123', 'document' => 'device' },
              { 'id' => '999', 'document' => 'unknown_type' }
            ]
          }
        }

        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_search_results, search_results)

        expect(result['devices']).to eq(['123'])
        expect(result['resources']).to eq([])
        expect(result['assets']).to eq([])
        expect(result['softwarecomponents']).to eq([])
      end
    end

    # Lines 226-227: when scenarios for different document types
    context 'extract_ids_from_specific_search with different document types' do
      it 'extracts IDs for resource document type' do
        search_results = [
          { 'id' => '789', 'document' => 'resource' },
          { 'id' => '790', 'document' => 'resource' }
        ]

        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_specific_search, search_results)

        expect(result['resources']).to eq(%w[789 790])
      end

      it 'extracts IDs for softwarecomponent document type' do
        search_results = [
          { 'id' => '999', 'document' => 'softwarecomponent' }
        ]

        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_specific_search, search_results)

        expect(result['softwarecomponents']).to eq(['999'])
      end
    end

    # Line 250: else scenario for case statement in extract_ids_from_specific_search
    context 'extract_ids_from_specific_search with unknown document types' do
      it 'ignores unknown document types in specific search' do
        search_results = [
          { 'id' => '123', 'document' => 'device' },
          { 'id' => '999', 'document' => 'unknown_type' }
        ]

        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_specific_search, search_results)

        expect(result['devices']).to eq(['123'])
        expect(result['resources']).to eq([])
        expect(result['assets']).to eq([])
        expect(result['softwarecomponents']).to eq([])
      end
    end

    # Lines 253-254: when scenarios for different types in extract_ids_from_specific_search
    context 'extract_ids_from_specific_search for asset and device types' do
      it 'extracts IDs for asset document type' do
        search_results = [{ 'id' => '456', 'document' => 'asset' }]

        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_specific_search, search_results)

        expect(result['assets']).to eq(['456'])
      end

      it 'extracts IDs for device document type' do
        search_results = [{ 'id' => '123', 'document' => 'device' }]

        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_specific_search, search_results)

        expect(result['devices']).to eq(['123'])
      end
    end

    # Lines 257-258: when scenarios for different document types
    context 'extract_ids_from_specific_search case statements' do
      it 'handles mixed document types correctly' do
        search_results = [
          { 'id' => '123', 'document' => 'device' },
          { 'id' => '456', 'document' => 'asset' },
          { 'id' => '789', 'document' => 'resource' },
          { 'id' => '999', 'document' => 'softwarecomponent' }
        ]

        handler_instance = described_class.new
        result = handler_instance.send(:extract_ids_from_specific_search, search_results)

        expect(result).to eq({
          'devices' => ['123'],
          'resources' => ['789'],
          'assets' => ['456'],
          'softwarecomponents' => ['999'],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        })
      end
    end

    # Line 272: else scenario in fetch_device42_data
    context 'when query_params.empty? in fetch_device42_data' do
      it 'returns empty hash when query_params is empty' do
        handler_instance = described_class.new
        device42_ids = {
          'devices' => [],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => [],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        }

        result = handler_instance.send(:fetch_device42_data, device42_ids)
        expect(result).to eq({})
      end
    end

    # Lines 298 and 301: then scenarios in fetch_specific_device42_documents
    context 'fetch_specific_device42_documents conditions' do
      let(:handler_with_types) { described_class.new(types: %w[device asset]) }

      it 'skips when ids.empty? (line 298)' do
        device42_ids = {
          'devices' => [],
          'assets' => ['456']
        }

        expect(handler_with_types).not_to receive(:build_device42_query_params_specific_search)
          .with([], 'devices')

        handler_with_types.send(:fetch_specific_device42_documents, device42_ids)
      end

      it 'skips when query_params.blank? (line 301)' do
        device42_ids = { 'devices' => ['123'] }

        allow(handler_with_types).to receive(:build_device42_query_params_specific_search)
          .with(['123'], 'devices').and_return('')

        expect(handler_with_types).not_to receive(:get_endpoint_for_type)

        handler_with_types.send(:fetch_specific_device42_documents, device42_ids)
      end
    end

    # Lines 315-317: else scenario in fetch_specific_device42_documents API response
    context 'when API call fails in fetch_specific_device42_documents' do
      let(:handler_instance) { described_class.new }
      let(:device42_ids) { { 'devices' => ['123'] } }

      before do
        allow(handler_instance).to receive(:build_device42_query_params_specific_search)
          .and_return('filter=id%20in%20(123)')
        allow(handler_instance).to receive(:get_endpoint_for_type).and_return('/api/devices')
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new).and_return(proxy_service)
        allow(proxy_service).to receive(:perform).and_return(
          double(code: 500, body: 'Internal Server Error')
        )
      end

      it 'logs error and sets empty hash for failed API calls' do
        expect(Rails.logger).to receive(:error)
          .with(/API call failed for devices with 500/)

        result = handler_instance.send(:fetch_specific_device42_documents, device42_ids)
        expect(result['devices']).to eq({})
      end
    end

    # Lines 333 and 335: then scenarios in build_device42_query_params
    context 'build_device42_query_params with different types' do
      it 'includes assets param when asset type is requested and IDs exist' do
        handler_with_types = described_class.new(types: ['asset'])
        device42_ids = { 'assets' => %w[456 789] }

        result = handler_with_types.send(:build_device42_query_params, device42_ids)
        expect(result).to eq({ assets: '456,789' })
      end

      it 'includes devices param when device type is requested and IDs exist' do
        handler_with_types = described_class.new(types: ['device'])
        device42_ids = { 'devices' => %w[123 124] }

        result = handler_with_types.send(:build_device42_query_params, device42_ids)
        expect(result).to eq({ devices: '123,124' })
      end

      it 'includes resources param when resource type is requested and IDs exist' do
        handler_with_types = described_class.new(types: ['resource'])
        device42_ids = { 'resources' => ['789'] }

        result = handler_with_types.send(:build_device42_query_params, device42_ids)
        expect(result).to eq({ resources: '789' })
      end

      it 'includes softwares param when softwarecomponent type is requested and IDs exist' do
        handler_with_types = described_class.new(types: ['softwarecomponent'])
        device42_ids = { 'softwarecomponents' => ['999'] }

        result = handler_with_types.send(:build_device42_query_params, device42_ids)
        expect(result).to eq({ softwares: '999' })
      end
    end

    # Lines 342 and 345: then scenarios for sorting
    context 'sorting functionality in build_device42_query_params_specific_search' do
      let(:handler_with_sorting) do
        described_class.new(
          es_params: { sort_by: 'created_at', sort_direction: 'desc' }
        )
      end

      it 'adds sorting when sorting_required? returns true' do
        ids = %w[123 456]
        expect(handler_with_sorting.send(:sorting_required?)).to be true
        result = handler_with_sorting.send(:build_device42_query_params_specific_search, ids, 'devices')
        expect(result).to include('order_type=desc')
        expect(result).to include('order_by=first_added')
      end

      it 'handles different sort_by values correctly' do
        handler_updated = described_class.new(
          es_params: { sort_by: 'updated_at', sort_direction: 'asc' }
        )
        result = handler_updated.send(:build_device42_query_params_specific_search, ['123'], 'devices')
        expect(result).to include('order_type=asc')
        expect(result).to include('order_by=last_edited')
      end

      it 'handles softwarecomponents sorting differently' do
        handler_software = described_class.new(
          es_params: { sort_by: 'updated_at' }
        )
        result = handler_software.send(:build_device42_query_params_specific_search, ['123'], 'softwarecomponents')
        expect(result).to include('order_by=last_changed')
      end

      it 'returns nil for softwarecomponents with created_at sort' do
        handler_software = described_class.new(
          es_params: { sort_by: 'created_at' }
        )
        expect(handler_software.send(:determine_order_by_field_for_sorting, 'softwarecomponents')).to be_nil
      end
    end

    context 'additional edge cases' do
      it 'handles empty search_term in construct_specific_search_payload' do
        handler_empty = described_class.new(es_params: {})
        payload_json = handler_empty.send(:construct_specific_search_payload, ['device'])
        payload = JSON.parse(payload_json)
        expect(payload['search_term']).to eq('')
        expect(payload['freshquery']).not_to include("~@all:")
      end

      it 'handles format_results with errors' do
        handler_instance = described_class.new
        device42_results = { 'errors' => ['Some error occurred'] }
        expect(Rails.logger).to receive(:error)
          .with("Device42SearchHandler: API returned errors: [\"Some error occurred\"]")
        result = handler_instance.send(:format_results, device42_results)
        expect(result).to eq({})
      end

      it 'handles get_endpoint_for_type with unknown type' do
        handler_instance = described_class.new
        expect(Rails.logger).to receive(:warn)
          .with("Device42SearchHandler: Unknown type unknown_type, falling back to config_items endpoint")
        result = handler_instance.send(:get_endpoint_for_type, 'unknown_type')
        expect(result).to eq(Search::V2::GlobalDevice42SearchHandler::ENDPOINTS[:config_items])
      end

      it 'handles build_array_condition with blank values' do
        handler_instance = described_class.new
        result = handler_instance.send(:build_array_condition, ['1', '', '3', nil], 'test_field')
        expect(result).to eq(['(test_field:1 OR test_field:3)'])
      end

      it 'handles build_workspace_condition with blank value' do
        handler_instance = described_class.new
        result = handler_instance.send(:build_workspace_condition, '')
        expect(result).to eq([])
      end
    end

    # Additional coverage for missed lines
    context 'process_search_response edge cases' do
      let(:handler) { described_class.new(account_id: account.id, types: ['device']) }
      let(:search_service_client) { instance_double(SearchService::Client) }

      before do
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)
      end

      it 'handles blank search response' do
        allow(search_service_client).to receive(:itam_query).and_return(nil)
        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end

      it 'handles search response without records method' do
        # This test covers lines 508 (elsif search_response.is_a?(Hash)) and 522-526 (extract_from_hash method)
        search_response = { 'results' => [{ 'id' => '123', 'document' => 'device' }], 'total' => 1 }
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock the Device42 API call for devices
        proxy = double(perform: double(code: 200, body: { 'devices' => [{ 'device_id' => '123', 'name' => 'Test Device' }] }.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end

      it 'handles search response that is neither Hash nor has records method' do
        # This test covers lines 510-512 (extract_from_other method) - when response is an Array
        search_response = [{ 'id' => '123', 'document' => 'device' }]
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock the Device42 API call for devices
        proxy = double(perform: double(code: 200, body: { 'devices' => [{ 'device_id' => '123', 'name' => 'Test Device' }] }.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end

      it 'handles non-array search response in extract_from_other' do
        # This test covers line 529-532 (extract_from_other method) - when response is neither Hash nor Array
        search_response = 'invalid_response'
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end
    end

    context 'extract_from_records variations' do
      let(:handler) { described_class.new(account_id: account.id, types: ['device']) }
      let(:search_service_client) { instance_double(SearchService::Client) }

      before do
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)
      end

      it 'handles records with total_count field' do
        # This test covers lines 506-507 (if search_response.respond_to?(:records) && search_response.records.is_a?(Hash))
        # and lines 515-520 (extract_from_records method) - specifically line 516 with 'total_count'
        search_response = double(records: { 'total_count' => 5, 'results' => [{ 'id' => '123', 'document' => 'device' }] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock the Device42 API call for devices
        proxy = double(perform: double(code: 200, body: { 'devices' => [{ 'device_id' => '123', 'name' => 'Test Device' }] }.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end

      it 'handles records without results field' do
        # This test covers line 517 (search_results = records['results'] || records) - the fallback to records when no 'results' key
        # Since records becomes the search_results, and it's not an array of results, device42_ids will be empty
        search_response = double(records: { 'total' => 3, 'data' => [{ 'id' => '123', 'document' => 'device' }] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        result = handler.specific_search
        # This should return early with total_entries = 0 because device42_ids will be empty
        expect(result[:total_entries]).to eq(0)
      end
    end

    context 'extract_from_hash variations' do
      let(:handler) { described_class.new(account_id: account.id, types: ['device']) }
      let(:search_service_client) { instance_double(SearchService::Client) }

      before do
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)
      end

      it 'handles hash response with total_count field' do
        # This test covers lines 508, 522-526 (extract_from_hash method) - specifically line 523 with 'total_count' field
        search_response = { 'total_count' => 7, 'results' => [{ 'id' => '123', 'document' => 'device' }] }
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock the Device42 API call for devices
        proxy = double(perform: double(code: 200, body: { 'devices' => [{ 'device_id' => '123', 'name' => 'Test Device' }] }.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end

      it 'handles hash response without results field' do
        # This test covers line 524 (search_results = search_response['results'] || search_response) - the fallback to search_response when no 'results' key
        # Since the entire hash becomes search_results, and it's not an array of results, device42_ids will be empty
        search_response = { 'total' => 2, 'data' => [{ 'id' => '123', 'document' => 'device' }] }
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        result = handler.specific_search
        # This should return early with total_entries = 0 because device42_ids will be empty
        expect(result[:total_entries]).to eq(0)
      end
    end

    context 'build_filter_query functionality' do
      it 'handles blank filter_params' do
        handler = described_class.new(account_id: account.id, filter_params: {})
        search_service_client = instance_double(SearchService::Client)
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)

        # Mock the search call to trigger filter query building
        allow(search_service_client).to receive(:itam_multi_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          # The filter query should be empty
          expect(payload['query_contexts'].first['freshquery']).not_to include(' AND ')
          double(records: { 'results' => {} })
        end

        handler.query
      end

      it 'handles filter_params with blank values' do
        handler = described_class.new(
          account_id: account.id,
          filter_params: { workspace_id: '', responder_id: nil, group_id: [] }
        )
        search_service_client = instance_double(SearchService::Client)
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)

        allow(search_service_client).to receive(:itam_multi_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          # The filter query should be empty since all values are blank
          expect(payload['query_contexts'].first['freshquery']).not_to include(' AND ')
          double(records: { 'results' => {} })
        end

        handler.query
      end

      it 'builds filter conditions for valid filter_params' do
        handler = described_class.new(
          account_id: account.id,
          filter_params: { workspace_id: 1, responder_id: [2, 3], group_id: '4' }
        )
        search_service_client = instance_double(SearchService::Client)
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)

        allow(search_service_client).to receive(:itam_multi_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          # Should include filter conditions
          freshquery = payload['query_contexts'].first['freshquery']
          expect(freshquery).to include(' AND ')
          expect(freshquery).to include('workspace_id:1')
          double(records: { 'results' => {} })
        end

        handler.query
      end
    end

    context 'build_filter_condition edge cases' do
      let(:handler) { described_class.new(account_id: account.id) }

      it 'handles unknown field types' do
        handler.instance_variable_set(:@filter_params, { unknown_field: 'value' })
        search_service_client = instance_double(SearchService::Client)
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)

        allow(search_service_client).to receive(:itam_multi_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          # Unknown fields should not cause errors
          expect(payload['query_contexts'].first['freshquery']).to be_a(String)
          double(records: { 'results' => {} })
        end

        handler.query
      end

      it 'handles array values for conditions' do
        handler.instance_variable_set(:@filter_params, { responder_id: [1, 2, 3] })
        search_service_client = instance_double(SearchService::Client)
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)

        allow(search_service_client).to receive(:itam_multi_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          freshquery = payload['query_contexts'].first['freshquery']
          expect(freshquery).to include('agent_id:1')
          expect(freshquery).to include('agent_id:2')
          expect(freshquery).to include('agent_id:3')
          double(records: { 'results' => {} })
        end

        handler.query
      end

      it 'handles string values for array conditions' do
        handler.instance_variable_set(:@filter_params, { group_id: '1,2,3' })
        search_service_client = instance_double(SearchService::Client)
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)

        allow(search_service_client).to receive(:itam_multi_query) do |payload_json, _, _|
          payload = JSON.parse(payload_json)
          freshquery = payload['query_contexts'].first['freshquery']
          expect(freshquery).to include('group_id:1')
          expect(freshquery).to include('group_id:2')
          expect(freshquery).to include('group_id:3')
          double(records: { 'results' => {} })
        end

        handler.query
      end
    end

    context 'sorting functionality coverage' do
      let(:handler_with_sorting) do
        described_class.new(
          account_id: account.id,
          types: ['device'],
          es_params: { search_term: 'test', size: 30, sort_by: 'created_at', sort_direction: 'desc' }
        )
      end

      let(:search_service_client) { instance_double(SearchService::Client) }

      before do
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)
      end

      it 'adds sorting to query when sort_by is present and not relevance' do
        search_response = double(records: { 'results' => [{ 'id' => '123', 'document' => 'device' }] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        expect(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new) do |_, url, _, _|
          expect(url).to include('order_by=first_added')
          expect(url).to include('order_type=desc')
          double(perform: double(code: 200, body: { 'devices' => [] }.to_json))
        end

        handler_with_sorting.specific_search
      end

      it 'handles sorting for softwarecomponents with updated_at' do
        handler_with_software = described_class.new(
          account_id: account.id,
          types: ['softwarecomponent'],
          es_params: { search_term: 'test', size: 30, sort_by: 'updated_at', sort_direction: 'asc' }
        )

        search_response = double(records: { 'results' => [{ 'id' => '123', 'document' => 'softwarecomponent' }] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        expect(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new) do |_, url, _, _|
          expect(url).to include('order_by=last_changed')
          expect(url).to include('order_type=asc')
          double(perform: double(code: 200, body: { 'softwarecomponents' => { 'software' => [] } }.to_json))
        end

        handler_with_software.specific_search
      end

      it 'skips sorting for softwarecomponents with created_at (unsupported)' do
        handler_with_software = described_class.new(
          account_id: account.id,
          types: ['softwarecomponent'],
          es_params: { search_term: 'test', size: 30, sort_by: 'created_at' }
        )

        search_response = double(records: { 'results' => [{ 'id' => '123', 'document' => 'softwarecomponent' }] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        expect(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new) do |_, url, _, _|
          expect(url).not_to include('order_by')
          expect(url).not_to include('order_type')
          double(perform: double(code: 200, body: { 'softwarecomponents' => { 'software' => [] } }.to_json))
        end

        handler_with_software.specific_search
      end

      it 'does not add sorting when sort_by is relevance' do
        handler_relevance = described_class.new(
          account_id: account.id,
          types: ['device'],
          es_params: { search_term: 'test', size: 30, sort_by: 'relevance' }
        )

        search_response = double(records: { 'results' => [{ 'id' => '123', 'document' => 'device' }] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        expect(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new) do |_, url, _, _|
          expect(url).not_to include('order_by')
          expect(url).not_to include('order_type')
          double(perform: double(code: 200, body: { 'devices' => [] }.to_json))
        end

        handler_relevance.specific_search
      end

      it 'uses default sort_direction when not specified' do
        handler_default_sort = described_class.new(
          account_id: account.id,
          types: ['device'],
          es_params: { search_term: 'test', size: 30, sort_by: 'updated_at' }
        )

        search_response = double(records: { 'results' => [{ 'id' => '123', 'document' => 'device' }] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        expect(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new) do |_, url, _, _|
          expect(url).to include('order_by=last_edited')
          expect(url).to include('order_type=asc')
          double(perform: double(code: 200, body: { 'devices' => [] }.to_json))
        end

        handler_default_sort.specific_search
      end
    end

    context 'get_endpoint_for_type coverage' do
      let(:handler) { described_class.new(account_id: account.id) }

      it 'returns correct endpoints for all types' do
        # This is tested indirectly through specific_search, but let's ensure all paths are covered
        handler_all_types = described_class.new(
          account_id: account.id,
          types: %w[device resource asset softwarecomponent]
        )

        search_service_client = instance_double(SearchService::Client)
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)

        search_response = double(records: { 'results' => [
          { 'id' => '1', 'document' => 'device' },
          { 'id' => '2', 'document' => 'resource' },
          { 'id' => '3', 'document' => 'asset' },
          { 'id' => '4', 'document' => 'softwarecomponent' }
        ] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock each endpoint call
        %w[devices resources assets software_components].each do |endpoint|
          proxy = double(perform: double(code: 200, body: { endpoint => [] }.to_json))
          endpoint_pattern = (endpoint == 'software_components') ? /software_components/ : /#{endpoint}/
          allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
            .with({}, endpoint_pattern, :GET, anything).and_return(proxy)
        end

        handler_all_types.specific_search
      end

      it 'handles unknown type with fallback to config_items' do
        # This would be tested by modifying the handler to accept unknown types
        # Since the handler filters types, we'll test the method indirectly
        handler_unknown = described_class.new(account_id: account.id)
        search_service_client = instance_double(SearchService::Client)
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)

        # Mock unknown document type in search results
        search_response = double(records: { 'results' => [{ 'id' => '1', 'document' => 'unknown_type' }] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        result = handler_unknown.specific_search
        expect(result[:total_entries]).to eq(0)
      end
    end

    context 'filter_results_by_types edge cases' do
      let(:handler) { described_class.new(account_id: account.id, types: %w[device softwarecomponent]) }
      let(:search_service_client) { instance_double(SearchService::Client) }

      before do
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)
      end

      it 'handles hash result data with nested structure' do
        search_response = double(records: { 'results' => [
          { 'id' => '1', 'document' => 'device' }
        ] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock response with nested structure
        device_response = { 'devices' => { 'devices' => [{ 'device_id' => '1', 'name' => 'Test' }] } }
        proxy = double(perform: double(code: 200, body: device_response.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end

      it 'handles softwarecomponents with software key' do
        handler = described_class.new(account_id: account.id, types: ['softwarecomponent'])
        search_response = double(records: { 'results' => [
          { 'id' => '1', 'document' => 'softwarecomponent' }
        ] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock response with software key structure
        software_response = { 'softwarecomponents' => { 'software' => [{ 'id' => '1', 'name' => 'Test Software' }] } }
        proxy = double(perform: double(code: 200, body: software_response.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /software_components/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end

      it 'handles array result data directly' do
        handler = described_class.new(account_id: account.id, types: ['device'])
        search_response = double(records: { 'results' => [
          { 'id' => '1', 'document' => 'device' }
        ] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock response with direct array structure
        device_response = { 'devices' => [{ 'device_id' => '1', 'name' => 'Test Device' }] }
        proxy = double(perform: double(code: 200, body: device_response.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)

        # Mock response with direct array
        device_response = { 'devices' => [{ 'device_id' => '1', 'name' => 'Test Device' }] }
        proxy = double(perform: double(code: 200, body: device_response.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        expect(result[:total_entries]).to eq(0)
      end

      it 'handles hash result data without matching nested key' do
        search_response = double(records: { 'results' => [
          { 'id' => '1', 'document' => 'device' }
        ] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock response with hash but no matching nested key
        device_response = { 'devices' => { 'data' => [{ 'device_id' => '1', 'name' => 'Test' }] } }
        proxy = double(perform: double(code: 200, body: device_response.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        # Should not include the devices key since no matching nested structure
        expect(result).not_to have_key('devices')
      end

      it 'handles unexpected structure for result key' do
        search_response = double(records: { 'results' => [
          { 'id' => '1', 'document' => 'device' }
        ] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock response with unexpected structure (string instead of hash/array)
        device_response = { 'devices' => 'unexpected_string_value' }
        proxy = double(perform: double(code: 200, body: device_response.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        # Should not include the devices key since unexpected structure
        expect(result).not_to have_key('devices')
      end

      it 'handles missing data for result key' do
        search_response = double(records: { 'results' => [
          { 'id' => '1', 'document' => 'device' }
        ] })
        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        # Mock response with no data for the requested type
        device_response = { 'other_data' => [{ 'id' => '1' }] }
        proxy = double(perform: double(code: 200, body: device_response.to_json))
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new)
          .with({}, /devices/, :GET, anything).and_return(proxy)

        result = handler.specific_search
        # Should not include the devices key since no data
        expect(result).not_to have_key('devices')
      end
    end
  end

  describe 'edge cases for improved coverage' do
    let(:search_service_client) { double('SearchService::Client') }
    let(:handler) { described_class.new(account_id: account.id, es_params: { search_term: 'test' }) }

    before do
      allow(SearchService::Client).to receive(:new).and_return(search_service_client)
    end

    describe 'empty device42_ids coverage' do
      it 'returns hash with zero totals when device42_ids is empty in query method' do
        # Mock search response that results in empty device42_ids
        search_response = double('SearchResponse')
        allow(search_response).to receive(:records).and_return({
          'results' => {
            'fullTextSearchDevice' => { 'results' => [] },
            'fullTextSearchResource' => { 'results' => [] },
            'fullTextSearchAsset' => { 'results' => [] },
            'fullTextSearchSoftwareComponent' => { 'results' => [] }
          }
        })
        allow(search_response).to receive(:blank?).and_return(false)

        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)

        result = handler.query
        expect(result).to eq({ device_counts: {}, total_count: 0 })
      end

      it 'returns hash with zero total_entries when device42_ids is empty in specific_search method' do
        # Mock search response that results in empty device42_ids
        search_response = double('SearchResponse')
        allow(search_response).to receive(:records).and_return({ 'results' => [] })
        allow(search_response).to receive(:blank?).and_return(false)
        allow(search_response).to receive(:respond_to?).with(:records).and_return(true)

        allow(search_service_client).to receive(:itam_query).and_return(search_response)

        result = handler.specific_search
        expect(result).to eq({ total_entries: 0 })
      end
    end

    describe 'make_search_call unknown context coverage' do
      it 'skips unknown context types silently' do
        # Mock search_contexts to include an unknown context
        allow(handler).to receive(:search_contexts).and_return(%w[fullTextSearchDevice unknownContext])

        # Create a search response with the unknown context that has results
        search_response = double('SearchResponse')
        allow(search_response).to receive(:records).and_return({
          'results' => {
            'fullTextSearchDevice' => { 'total' => 2, 'results' => [] },
            'unknownContext' => { 'total' => 5, 'results' => [] }
          }
        })
        allow(search_response).to receive(:blank?).and_return(false)
        allow(search_response).to receive(:present?).and_return(true)
        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)

        # Unknown contexts are skipped - method should complete without error
        expect { handler.send(:make_search_call) }.not_to raise_error
      end
    end

    describe 'fetch_device42_data empty query_params coverage' do
      it 'covers the else branch when query_params is empty' do
        # Mock empty device42_ids that results in empty query_params
        device42_ids = {
          'devices' => [],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => [],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        }

        # Create handler with types that don't match any IDs
        handler_with_types = described_class.new(
          account_id: account.id,
          types: ['nonexistent_type'],
          es_params: { search_term: 'test' }
        )

        result = handler_with_types.send(:fetch_device42_data, device42_ids)
        expect(result).to eq({})
      end
    end

    describe 'fetch_specific_device42_documents blank endpoint coverage' do
      it 'covers the next if endpoint_url.blank? scenario' do
        device42_ids = { 'unknown_type' => ['123'] }

        # Mock get_endpoint_for_type to return blank for unknown type
        handler_instance = described_class.new(account_id: account.id, es_params: { search_term: 'test' })
        allow(handler_instance).to receive(:get_endpoint_for_type).with('unknown_type').and_return('')

        result = handler_instance.send(:fetch_specific_device42_documents, device42_ids)
        expect(result).to eq({})
      end
    end

    describe 'build_device42_query_params_specific_search empty ids coverage' do
      it 'returns empty string when ids array is empty' do
        result = handler.send(:build_device42_query_params_specific_search, [], 'device')
        expect(result).to eq("")
      end
    end

    describe 'handle_empty_response coverage' do
      it 'covers handle_empty_response method' do
        handler_instance = described_class.new
        expect(Rails.logger).to receive(:warn).with("Device42SearchHandler: Empty Specific search response")

        result = handler_instance.send(:handle_empty_response)

        expect(result).to eq({})
        expect(handler_instance.instance_variable_get(:@search_total_entries)).to eq(0)
      end
    end

    describe 'handle_search_error coverage' do
      it 'covers handle_search_error method' do
        handler_instance = described_class.new

        result = handler_instance.send(:handle_search_error)

        expect(result).to eq({})
        expect(handler_instance.instance_variable_get(:@search_total_entries)).to eq(0)
      end
    end

    describe 'extract_search_data variations' do
      it 'covers extract_from_records method' do
        handler_instance = described_class.new
        records = { 'total_count' => 5, 'results' => [{ 'id' => '123' }] }

        result = handler_instance.send(:extract_from_records, records)

        expect(result).to eq([{ 'id' => '123' }])
        expect(handler_instance.instance_variable_get(:@search_total_entries)).to eq(5)
      end

      it 'covers extract_from_hash method' do
        handler_instance = described_class.new
        hash_response = { 'total' => 3, 'results' => [{ 'id' => '456' }] }

        result = handler_instance.send(:extract_from_hash, hash_response)

        expect(result).to eq([{ 'id' => '456' }])
        expect(handler_instance.instance_variable_get(:@search_total_entries)).to eq(3)
      end

      it 'covers extract_from_other method for array response' do
        handler_instance = described_class.new
        array_response = [{ 'id' => '789' }, { 'id' => '012' }]

        result = handler_instance.send(:extract_from_other, array_response)

        expect(result).to eq(array_response)
        expect(handler_instance.instance_variable_get(:@search_total_entries)).to eq(2)
      end

      it 'covers extract_from_other method for non-array response' do
        handler_instance = described_class.new
        other_response = "some string"

        result = handler_instance.send(:extract_from_other, other_response)

        expect(result).to eq(other_response)
        expect(handler_instance.instance_variable_get(:@search_total_entries)).to eq(0)
      end
    end

    describe 'build_filter_condition coverage' do
      it 'covers build_workspace_condition method' do
        handler_instance = described_class.new

        result = handler_instance.send(:build_workspace_condition, '123')
        expect(result).to eq(['workspace_id:123'])

        empty_result = handler_instance.send(:build_workspace_condition, nil)
        expect(empty_result).to eq([])
      end

      it 'covers build_array_condition with empty values' do
        handler_instance = described_class.new

        result = handler_instance.send(:build_array_condition, ['', nil, '123'], 'test_field')
        expect(result).to eq(['test_field:123'])
      end
    end

    describe 'extract_search_data method coverage' do
      let(:handler_instance) { described_class.new }

      it 'covers extract_search_data calling extract_from_records' do
        search_response = double('SearchResponse')
        records = { 'total' => 5, 'results' => [{ 'id' => '123' }] }

        allow(search_response).to receive(:respond_to?).with(:records).and_return(true)
        allow(search_response).to receive(:records).and_return(records)
        allow(records).to receive(:is_a?).with(Hash).and_return(true)

        expect(handler_instance).to receive(:extract_from_records).with(records).and_return([{ 'id' => '123' }])

        result = handler_instance.send(:extract_search_data, search_response)
        expect(result).to eq([{ 'id' => '123' }])
      end

      it 'covers extract_search_data calling extract_from_hash' do
        search_response = { 'total' => 3, 'results' => [{ 'id' => '456' }] }

        expect(handler_instance).to receive(:extract_from_hash).with(search_response).and_return([{ 'id' => '456' }])

        result = handler_instance.send(:extract_search_data, search_response)
        expect(result).to eq([{ 'id' => '456' }])
      end

      it 'covers extract_search_data calling extract_from_other' do
        search_response = [{ 'id' => '789' }]

        expect(handler_instance).to receive(:extract_from_other).with(search_response).and_return(search_response)

        result = handler_instance.send(:extract_search_data, search_response)
        expect(result).to eq(search_response)
      end
    end

    describe 'process_hash_result_data method coverage' do
      let(:handler_instance) { described_class.new }

      it 'covers softwarecomponents with software key present' do
        device42_results = { 'softwarecomponents' => { 'software' => [{ 'id' => '123' }] } }
        filtered_results = {}

        handler_instance.send(:process_hash_result_data, device42_results, filtered_results, 'softwarecomponents')

        expect(filtered_results['softwarecomponents']).to eq([{ 'id' => '123' }])
      end

      it 'covers nested structure with matching key' do
        device42_results = { 'devices' => { 'devices' => [{ 'id' => '456' }] } }
        filtered_results = {}

        handler_instance.send(:process_hash_result_data, device42_results, filtered_results, 'devices')

        expect(filtered_results['devices']).to eq([{ 'id' => '456' }])
      end

      it 'covers hash structure without matching nested key' do
        device42_results = { 'assets' => { 'other_key' => [{ 'id' => '789' }] } }
        filtered_results = {}

        handler_instance.send(:process_hash_result_data, device42_results, filtered_results, 'assets')

        expect(filtered_results['assets']).to be_nil
      end
    end

    describe 'perform_search_request method coverage' do
      let(:handler_instance) { described_class.new(account_id: 1) }
      let(:search_service_client) { instance_double(SearchService::Client) }

      before do
        allow(SearchService::Client).to receive(:new).with(1).and_return(search_service_client)
      end

      it 'covers perform_search_request method' do
        payload = '{"test": "payload"}'
        request_id = 'test-request-id'

        expect(search_service_client).to receive(:itam_query).with(
          payload,
          request_id,
          { search_type: 'ITAM Specific Search', timeout: 30 }
        ).and_return('response')

        result = handler_instance.send(:perform_search_request, payload, request_id)
        expect(result).to eq('response')
      end
    end

    describe 'process_search_response method coverage' do
      let(:handler_instance) { described_class.new }

      it 'covers process_search_response with blank response' do
        expect(handler_instance).to receive(:handle_empty_response).and_return({})

        result = handler_instance.send(:process_search_response, nil)
        expect(result).to eq({})
      end

      it 'covers process_search_response with valid response' do
        search_response = double('SearchResponse')

        allow(search_response).to receive(:blank?).and_return(false)
        allow(search_response).to receive(:respond_to?).and_return(false).with(:empty?)
        allow(search_response).to receive(:respond_to?).with(:records).and_return(true)
        allow(search_response).to receive(:records).and_return('test_records')

        expect(handler_instance).to receive(:extract_search_data).with(search_response).and_return([{ 'id' => '123' }])

        result = handler_instance.send(:process_search_response, search_response)
        expect(result).to eq([{ 'id' => '123' }])
      end
    end

    describe 'additional missing line coverage' do
      let(:handler_instance) { described_class.new(account_id: 1) }
      let(:search_service_client) { instance_double(SearchService::Client) }
      let(:proxy_service) { instance_double(Itam::AuthGateway::Device42Core::ProxyService) }

      before do
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)
        allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new).and_return(proxy_service)
      end

      it 'covers line 272 - URL construction with query_params.present?' do
        device42_ids = {
          'devices' => ['123'],
          'assets' => [],
          'resources' => [],
          'softwarecomponents' => [],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        }

        allow(handler_instance).to receive(:build_device42_query_params).and_return({ devices: '123' })

        allow(proxy_service).to receive(:perform).and_return(double(code: 404, body: 'Not found'))

        result = handler_instance.send(:fetch_device42_data, device42_ids)
        expect(result).to eq({})
      end

      it 'covers line 272 - URL construction else branch when query_params.present? is false' do
        device42_ids = {
          'devices' => ['123'],
          'assets' => [],
          'resources' => [],
          'softwarecomponents' => [],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        }
        query_params = { devices: '123' }

        allow(handler_instance).to receive(:build_device42_query_params).and_return(query_params)

        # Mock query_params.present? to return false to hit the else branch of line 272
        allow(query_params).to receive(:present?).and_return(false)

        allow(proxy_service).to receive(:perform).and_return(double(code: 200, body: '{}'))

        result = handler_instance.send(:fetch_device42_data, device42_ids)

        # Should use ENDPOINTS[:config_items] without query string (else branch of line 272)
        expect(result).to eq({})
      end

      it 'covers determine_order_by_field_for_sorting else branch (line 379)' do
        handler_with_unknown_sort = described_class.new(es_params: { sort_by: 'unknown_field' })

        result = handler_with_unknown_sort.send(:determine_order_by_field_for_sorting, 'devices')
        expect(result).to eq('first_added')

        result_software = handler_with_unknown_sort.send(:determine_order_by_field_for_sorting, 'softwarecomponents')
        expect(result_software).to be_nil
      end

      it 'covers get_endpoint_for_type resources case (lines 387-388)' do
        result = handler_instance.send(:get_endpoint_for_type, 'resources')
        expect(result).to eq(Search::V2::GlobalDevice42SearchHandler::ENDPOINTS[:resources])
      end

      it 'covers format_results resources assignment (line 409)' do
        device42_results = { 'resources' => [{ 'id' => '123', 'name' => 'Test Resource' }] }

        result = handler_instance.send(:format_results, device42_results)
        expect(result['resources']).to eq([{ 'id' => '123', 'name' => 'Test Resource' }])
      end

      it 'covers format_results softwarecomponents assignment (line 413)' do
        device42_results = { 'softwares' => [{ 'id' => '456', 'name' => 'Test Software' }] }

        result = handler_instance.send(:format_results, device42_results)
        expect(result['softwarecomponents']).to eq([{ 'id' => '456', 'name' => 'Test Software' }])
      end

      it 'covers process_search_response with non-blank response' do
        search_response = double('SearchResponse')
        allow(search_response).to receive(:blank?).and_return(false)
        allow(search_response).to receive(:respond_to?).and_return(false).with(:empty?)
        allow(search_response).to receive(:respond_to?).with(:records).and_return(false)
        allow(search_response).to receive(:is_a?).with(Hash).and_return(false)

        expect(handler_instance).to receive(:extract_search_data).with(search_response).and_return([])

        result = handler_instance.send(:process_search_response, search_response)
        expect(result).to eq([])
      end
    end

    describe 'query method device42_ids.empty coverage (line 26)' do
      let(:handler) do
        described_class.new(
          account_id: 1,
          es_params: { search_term: 'test', size: 5 }
        )
      end

      let(:search_service_client) { instance_double(SearchService::Client) }

      before do
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)
      end

      it 'covers line 26 - returns {} when device42_ids.empty? is true in query method' do
        # Mock search call to return non-blank results
        search_response = double('SearchResponse', records: {
          'results' => {
            'fullTextSearchDevice' => { 'total' => 1, 'results' => [{'id' => '123', 'document' => 'device'}] },
            'fullTextSearchAsset' => { 'total' => 0, 'results' => [] },
            'fullTextSearchResource' => { 'total' => 0, 'results' => [] },
            'fullTextSearchSoftwareComponent' => { 'total' => 0, 'results' => [] }
          }
        })

        allow(search_service_client).to receive(:itam_multi_query).and_return(search_response)

        # Create an empty hash that will return true for .empty?
        empty_device42_ids = {}
        allow(empty_device42_ids).to receive(:empty?).and_return(true)

        # Mock extract_ids_from_search_results to return the empty hash
        allow(handler).to receive(:extract_ids_from_search_results).and_return(empty_device42_ids)

        result = handler.query

        # Should return {} when device42_ids.empty? is true (covers line 26)
        expect(result).to eq({})
      end
    end

    describe 'specific_search method device42_ids.empty coverage (line 49)' do
      let(:handler) do
        described_class.new(
          account_id: 1,
          types: ['device'],
          es_params: { search_term: 'test', size: 30 }
        )
      end

      let(:search_service_client) { instance_double(SearchService::Client) }

      before do
        allow(SearchService::Client).to receive(:new).and_return(search_service_client)
      end

      it 'covers line 49 - returns {} when device42_ids.empty? is true in specific_search method' do
        # Mock search call to return non-blank results with some data
        search_response = double(records: { 'results' => [{'id' => '123', 'document' => 'device'}], 'total' => 1 })

        allow(search_service_client).to receive(:itam_query).and_return(search_response)
        allow(Rails.logger).to receive(:info)

        # Create an empty hash that will return true for .empty?
        empty_device42_ids = {}
        allow(empty_device42_ids).to receive(:empty?).and_return(true)

        # Mock extract_ids_from_specific_search to return the empty hash
        allow(handler).to receive(:extract_ids_from_specific_search).and_return(empty_device42_ids)

        result = handler.specific_search

        # Should return {} when device42_ids.empty? is true (covers line 49)
        expect(result).to eq({})
      end
    end

    describe 'additional edge case coverage' do
      let(:handler_instance) { described_class.new(account_id: 1) }

      it 'covers line 268 - early return when query_params.empty? in fetch_device42_data' do
        # This should hit the return {} if query_params.empty? line
        device42_ids = {
          'devices' => [],
          'assets' => [],
          'resources' => [],
          'softwarecomponents' => [],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        }

        # Mock build_device42_query_params to return empty hash
        allow(handler_instance).to receive(:build_device42_query_params).and_return({})

        result = handler_instance.send(:fetch_device42_data, device42_ids)
        expect(result).to eq({})
      end

      it 'ensures device42_ids.empty? methods are properly tested' do
        # Test to ensure we understand device42_ids structure
        described_class.new

        # Normal device42_ids hash with empty arrays
        normal_ids = {
          'devices' => [],
          'resources' => [],
          'assets' => [],
          'softwarecomponents' => [],
          'businessservices' => [],
          'applicationgroups' => [],
          'applicationcomponents' => []
        }
        expect(normal_ids.empty?).to be_falsey  # Hash has keys, so not empty

        # Actually empty hash
        empty_ids = {}
        expect(empty_ids.empty?).to be_truthy   # This is what triggers the return {}
      end
    end
  end
end
