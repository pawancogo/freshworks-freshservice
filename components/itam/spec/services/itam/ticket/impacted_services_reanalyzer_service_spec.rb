# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../helpers/impacted_services_analyzer_test_helper'

RSpec.describe Itam::Ticket::ImpactedServicesReanalyzerService, type: :service do
  include Itil::ItilModuleHelper
  include Cmdb::ProductHelper
  include TicketHelper
  include Itam::ImpactedServicesAnalyzerTestHelper
  include Itam::AssociatedCisTestHelper

  before_all do
    Account.current.enable_itam_powered_from_device42!
  end

  after(:all) do
    Account.current.clear_itam_powered_from_device42!
  end

  let(:ticket) { @account.tickets.incidents.first || create_ticket }
  let(:alert_id) { Faker::Number.number(digits: 8) }
  let(:service_instance) { described_class.new(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', event_information: { id: alert_id }) }
  let(:api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:service_impacts) { build_impacts_response([11, 12]) }
  let(:assets) { generate_ci_ids(2) }
  let(:services) { Array.new(3) { Faker::Number.number(digits: 2) } }

  def build_ticket_association(ticket, association_type, attributes)
    attributes_hash = {}
    # Populate the hash with column names and placeholder values
    ticket.send(association_type).column_names.each do |column_name|
      attributes_hash[column_name] = attributes[column_name.to_sym]
    end
    attributes_hash
  end

  describe '#initialize' do
    it 'initializes with valid parameters' do
      service = described_class.new(
        requestable_id: ticket.id,
        requestable_type: 'Helpdesk::Ticket',
        event_information: { id: alert_id }
      )
      expect(service).to be_a(described_class)
    end

    it 'loads the requestable object correctly' do
      service = described_class.new(
        requestable_id: ticket.id,
        requestable_type: 'Helpdesk::Ticket',
        event_information: { id: alert_id }
      )
      expect(service.send(:requestable)).to eq(ticket)
    end

    it 'stores event information correctly' do
      event_info = { id: alert_id, source: 'test' }
      service = described_class.new(
        requestable_id: ticket.id,
        requestable_type: 'Helpdesk::Ticket',
        event_information: event_info
      )
      expect(service.send(:event_information)).to eq(event_info)
    end
  end

  describe '#call' do
    let(:mock_impacted_service_ids) { [1, 2, 3] }

    before do
      stub_const('Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT', 4)
      allow_any_instance_of(Itam::Cmdb::Request).to receive(:push_to_central_v2?).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2?).and_return(false)
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client)
      allow(api_client).to receive(:get).and_return(service_impacts)
    end

    it 'calls all required methods in sequence' do
      service = service_instance
      expect(service).to receive(:reanalyze_impacted_services).and_return(mock_impacted_service_ids)
      expect(service).to receive(:dissociate_missing_services).with(ticket, mock_impacted_service_ids)
      expect(service).to receive(:associate_impacted_services).with(ticket, mock_impacted_service_ids)
      service.call
    end

    it 'handles empty impacted service ids' do
      service = service_instance
      allow(service).to receive(:reanalyze_impacted_services).and_return([])
      expect(service).to receive(:dissociate_missing_services).with(ticket, [])
      expect(service).to receive(:associate_impacted_services).with(ticket, [])
      service.call
    end

    it 'handles large number of assets efficiently' do
      allow(api_client).to receive(:get).and_return(build_impacts_response([11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25]))
      stub_const('Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT', 10)
      large_assets = generate_ci_ids(15)
      requests = []
      large_assets.each do |id|
        requests << build_ticket_association(ticket, :device42_cmdb_requests, {
          id: Faker::Number.number(digits: 8),
          item_id: id,
          item_type: 1,
          account_id: @account.id,
          requestable_id: ticket.id,
          requestable_type: 'Helpdesk::Ticket',
          added_by: Itam::Cmdb::Request::ADDED_BY[:user]
        })
      end
      Itam::Cmdb::Request.import(requests)
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', event_information: { id: alert_id })
      # Should not exceed the maximum limit
      expect(ticket.impacted_itam_services.count).to be <= 10
    end
  end

  describe '#reanalyze_impacted_services' do
    let(:mock_request) { double('request', item_id: 1) }
    let(:mock_relation) { double('relation') }

    before do
      stub_const('Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT', 4)
    end

    it 'respects MAX_IMPACTED_SERVICES_PER_INCIDENT' do
      service = service_instance
      stub_const('Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT', 2)
      allow(ticket).to receive(:cmdb_requests).and_return(mock_relation)
      allow(mock_relation).to receive(:non_impacted_itam_services).and_return(mock_relation)
      allow(mock_relation).to receive(:find_each).with(batch_size: 300).and_yield(mock_request).and_yield(mock_request).and_yield(mock_request)
      allow(service).to receive(:find_impacted_services).with(1).and_return([1, 2, 3])
      result = service.send(:reanalyze_impacted_services)
      expect(result.length).to be <= 2
    end

    it 'handles no impacted assets' do
      service = service_instance
      allow(ticket).to receive(:cmdb_requests).and_return(mock_relation)
      allow(mock_relation).to receive(:non_impacted_itam_services).and_return(mock_relation)
      allow(mock_relation).to receive(:find_each).with(batch_size: 300)
      result = service.send(:reanalyze_impacted_services)
      expect(result).to eq([])
    end

    it 'should clear stale impacts if it exists for an associated CI in Freshservice, but removed from the Device42 system' do
      service_double = instance_double(Itam::Utils::ApiClientService)
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(service_double)
      health_status_update_mock = stub_update_business_service_channel_api
      allow(service_double).to receive(:post).and_return(health_status_update_mock)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:config_item_details).and_return(Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService::CI_CENTRAL_FIELDS.index_with { [] })
      ci_one = assets[0]
      ci_two = assets[1]
      service_impact = build_impacts_response([313])
      is_reader_double = instance_double('ImpactedServicesReader')
      ci_reader_double = instance_double('ConfigItemsReader')
      config_item_response = {businessapps: [{businessapp_id: 314, name: 'asset_314'}]}.with_indifferent_access
      ticket.cmdb_requests.new(item_id: ci_one, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
      ticket.cmdb_requests.new(item_id: ci_two, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
      ticket.cmdb_requests.new(item_id: 313, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser]).save!
      ticket.cmdb_requests.new(item_id: 314, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser]).save!
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(is_reader_double)
      allow(Itam::Services::Cmdb::ConfigItemsReader).to receive(:new).and_return(ci_reader_double)
      allow(ci_reader_double).to receive(:list).and_return(config_item_response)
      allow(is_reader_double).to receive(:list).and_return(service_impact)
      Sidekiq::Testing.inline! { ticket.cmdb_requests.find_by(item_id: ci_one).destroy! }
      expect(ticket.impacted_itam_services.size).to be(1)
      expect(ticket.cmdb_requests.size).to be(2)
    end
  end

  describe 'Impacted Services Analyzer' do
    context 'when some impacts are no longer associated with any configuration items (CIs)' do
      before do
        @account.enable_itam_powered_from_device42!
        # Setup: Two CIs associated with two shared impacts initially
        @initial_impacts = build_impacts_response([101, 102]) # Impact IDs
        @ci1, @ci2 = generate_ci_ids(2)
        @service = service_instance
        ticket.cmdb_requests.new(item_id: @ci1, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
        ticket.cmdb_requests.new(item_id: @ci2, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      it 'removes the stale impact that is no longer associated with any CI' do
        # Execute analyzer logic
        allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: build_impacts_response([102, 103])))
        @service.send(:call)
        associations = @account.cmdb_requests
        expect(associations.size).to be(4)
        # Stub the impacted services reader to simulate new impacts where one is removed
        allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: build_impacts_response([102])))
        config_item_response = {businessapps: [{businessapp_id: 314, name: 'asset_314'}]}.with_indifferent_access
        allow(Itam::Services::Cmdb::ConfigItemsReader).to receive(:new).and_return(double('Reader', list: config_item_response))
        @service.send(:call)
        expect(@account.cmdb_requests.size).to be(3)
        expect(@account.cmdb_requests.pluck(:item_id).sort).to eq([@ci1, @ci2, 102].sort)
      end
    end
  end
end
