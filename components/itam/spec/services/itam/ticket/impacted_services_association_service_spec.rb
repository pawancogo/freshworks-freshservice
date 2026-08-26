# frozen_string_literal: true
require_relative '../../../spec_helper'
require_relative '../../../helpers/impacted_services_analyzer_test_helper'

RSpec.describe Itam::Ticket::ImpactedServicesAssociationService, type: :service do
  include Itil::ItilModuleHelper
  include Cmdb::ProductHelper
  include TicketHelper
  include Itam::ImpactedServicesAnalyzerTestHelper

  before_all do
    Account.current.enable_itam_powered_from_device42!
  end

  after(:all) do
    Account.current.clear_itam_powered_from_device42!
  end

  let(:ticket) { @account.tickets.incidents.first || create_ticket }
  let(:alert_id) { Faker::Number.number(digits: 8) }
  let(:api_client) { instance_double(Itam::Utils::ApiClientService) }
  let(:service_impacts) { build_impacts_response([11, 12]) }
  let(:assets) { Array.new(2) { Faker::Number.number(digits: 2) } }
  let(:services) { Array.new(3) { Faker::Number.number(digits: 2) } }

  describe 'When associating any CI with Incident' do

    before do
      stub_const('Itam::Constants::CMDB_REQUEST_MAX_LIMIT', 4)
      allow_any_instance_of(Itam::Cmdb::Request).to receive(:push_to_central_v2?).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2?).and_return(false)
      allow(Itam::Utils::ApiClientService).to receive(:new).and_return(api_client)
      allow(api_client).to receive(:get).and_return(service_impacts)

    end

    it 'Automatically attach impacted services related to the attached CI' do
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: assets[0], item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices], event_information: { id: alert_id })
      expected_services = service_impacts['associations'].map { |x| x['id'].to_i }.sort
      ticket.impacted_itam_services.each do |service|
        expect(expected_services.include?(service.item_id)).to be(true)
        expect(service.added_by).to be(Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser])
      end
    end

    it 'Automatically attach impacted services related to attached item without reattaching existing attached service' do
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: assets[0], item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices], event_information: { id: alert_id })
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: assets[1], item_type: Itam::Cmdb::Request::ITEM_TYPE[:devices], event_information: { id: alert_id })
      expect(ticket.impacted_itam_services.count).to be(2)
    end

    it 'Adding a service propagates impacted services along with the attached service' do
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: services[1], item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], event_information: { id: alert_id })
      expected_services = service_impacts['associations'].map { |x| x['id'].to_i }.sort
      expect(ticket.impacted_itam_services.pluck(:item_id).sort).to eq(expected_services)
    end
  end

  describe 'when service impacts limit exceeds 120' do
    before do
      service_impacts300 = build_impacts_response((1..300).to_a)
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: service_impacts300))
      @ci_id = Faker::Number.number(digits: 2)
    end

    it 'should not store more than 120 service impacts for a single incident' do
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], event_information: { id: alert_id })
      impacted_services = ticket.impacted_itam_services
      expect(impacted_services.size).to be(Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT)
    end
  end
end
