# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::SearchV2::SearchCombinerService, type: :service do
  include TicketHelper
  include Catalog::ItemHelper

  let(:account) { Account.current }
  let(:user) { create_dummy_customer }
  let(:es_payload) { { query: 'test' } }
  let(:request_id) { 'test_request_id' }
  let(:template_names) { %w[serviceCatalogSearch portalCatalogItemSearch ticketSearch] }
  let(:spotlight) { false }
  let(:paginate_params) { { page: 1, per_page: 10 } }
  let(:search_term) { 'test search' }
  let(:service_args) do
    {
      es_payload: es_payload,
      request_id: request_id,
      template_names: template_names,
      spotlight: spotlight,
      paginate_params: paginate_params,
      search_term: search_term
    }
  end

  let(:service) { described_class.new(service_args) }

  before(:each) do
    account.make_current
    user.make_current
  end

  describe '#fetch_results' do
    let(:es_search_request) { double('SearchService::Request') }
    let(:es_response) { double('SearchService::Response') }
    let(:aurora_search_request) { double('AuroraSearchService::Request') }
    let(:aurora_response) { double('AuroraSearchService::Response') }
    let(:es_circuit) { double('Circuit') }
    let(:aurora_circuit) { double('Circuit') }
    let(:typhoeus_request_es) { double('Typhoeus::Request') }
    let(:typhoeus_request_aurora) { double('Typhoeus::Request') }
    let(:category) { create_service_category }
    let(:catalog_item1) { create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }
    let(:catalog_item2) { create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) }
    let(:es_items) { [double('Ticket', class: Helpdesk::Ticket)] }

    before(:each) do
      allow(SearchService::Client).to receive(:new).with(account.id).and_return(double('SearchService::Client', multi_query_request: es_search_request))
      allow(es_search_request).to receive(:send).with(:circuit).and_return(es_circuit)
      allow(es_search_request).to receive(:typhoeus_request).and_return(typhoeus_request_es)
      allow(es_search_request).to receive(:response).and_return(es_response)
      allow(AuroraSearchService::Client).to receive(:new).with(account_id: account.id).and_return(double('AuroraSearchService::Client', query_request: aurora_search_request))
      allow(aurora_search_request).to receive(:circuit).and_return(aurora_circuit)
      allow(aurora_search_request).to receive(:typhoeus_request).and_return(typhoeus_request_aurora)
      allow(aurora_search_request).to receive(:response).and_return(aurora_response)
      allow(ParallelExecution).to receive(:execute)
      allow(es_response).to receive(:records_with_ar_multi).with(spotlight, account.id, paginate_params, anything).and_return([es_items, 1])
    end
  end

  describe '#aurora_params' do
    it 'constructs correct aurora search parameters' do
      aurora_params = service.send(:aurora_params)
      expect(aurora_params[:search_term]).to eq(search_term)
      expect(aurora_params[:page]).to eq(1)
      expect(aurora_params[:per_page]).to eq(10)
      expect(aurora_params[:freshquery]).to be_a(String)
    end

    it 'includes catalog item FQL with visibility filters' do
      expect(Catalog::Item).to receive(:build_catalog_item_fql).with(nil, { only_published: true, visibility_filter: true, applicable_to_workspace_id: nil }).and_call_original
      service.send(:aurora_params)
    end
  end

  describe '#construct_applicable_to_workspace_id' do
    let(:workspace_id) { Faker::Number.digit }

    context 'when user has tagged_workspace_id' do
      before(:each) do
        allow(user).to receive(:tagged_workspace_id).and_return(workspace_id)
      end

      it 'constructs applicable_to_workspace_id' do
        workspace_param = service.send(:construct_applicable_to_workspace_id, workspace_id)
        expect(workspace_param).to be_present
      end
    end

    context 'when user does not have tagged_workspace_id' do
      before(:each) do
        allow(user).to receive(:tagged_workspace_id).and_return(nil)
      end

      it 'returns empty array' do
        workspace_param = service.send(:construct_applicable_to_workspace_id, nil)
        expect(workspace_param).to eq([])
      end
    end

    context 'when user is not present' do
      before(:each) do
        allow(user).to receive(:present?).and_return(false)
      end

      it 'returns empty array' do
        aurora_params = service.send(:aurora_params)
        expect(aurora_params[:applicable_to_workspace_id]).to be_nil
      end
    end
  end

  describe 'parallel execution' do
    let(:es_search_request) { double('SearchService::Request') }
    let(:aurora_search_request) { double('AuroraSearchService::Request') }
    let(:es_circuit) { double('Circuit') }
    let(:aurora_circuit) { double('Circuit') }

    before(:each) do
      allow(SearchService::Client).to receive(:new).and_return(double('SearchService::Client', multi_query_request: es_search_request))
      allow(AuroraSearchService::Client).to receive(:new).and_return(double('AuroraSearchService::Client', query_request: aurora_search_request))
      allow(es_search_request).to receive(:send).with(:circuit).and_return(es_circuit)
      allow(es_search_request).to receive(:typhoeus_request).and_return(double('Typhoeus::Request'))
      allow(es_search_request).to receive(:response).and_return(double('Response', records_with_ar_multi: [[], 0]))
      allow(aurora_search_request).to receive(:circuit).and_return(aurora_circuit)
      allow(aurora_search_request).to receive(:typhoeus_request).and_return(double('Typhoeus::Request'))
      allow(aurora_search_request).to receive(:response).and_return(double('Response', records_with_ar: []))
      allow(Catalog::MultiLingual::ItemTranslation).to receive(:load_translations_excluding_fields)
      allow(ParallelExecution).to receive(:execute)
    end

    it 'executes ES and Aurora requests in parallel' do
      expect(ParallelExecution).to receive(:execute).with(hash_including(es_circuit, aurora_circuit))
      service.fetch_results
    end

    it 'uses correct timeout for ES search' do
      expect(SearchService::Client).to receive(:new).with(account.id).and_return(
        double('SearchService::Client').tap do |client|
          expect(client).to receive(:multi_query_request).with(
            es_payload, request_id, hash_including(search_type: anything, timeout: 30)
          ).and_return(es_search_request)
        end
      )
      service.fetch_results
    end

    it 'uses correct timeout for Aurora search' do
      expect(AuroraSearchService::Client).to receive(:new).with(account_id: account.id).and_return(
        double('AuroraSearchService::Client').tap do |client|
          expect(client).to receive(:query_request).with(
            anything, hash_including(search_type: 'template_name', timeout: 10), 'service_catalog'
          ).and_return(aurora_search_request)
        end
      )
      service.fetch_results
    end
  end

  describe 'integration with Catalog::ItemApiMethods' do
    it 'includes Catalog::ItemApiMethods module' do
      expect(described_class.included_modules).to include(Catalog::ItemApiMethods)
    end

    it 'has access to construct_applicable_to_workspace_id method' do
      expect(service.respond_to?(:construct_applicable_to_workspace_id, true)).to be_truthy
    end
  end
end
