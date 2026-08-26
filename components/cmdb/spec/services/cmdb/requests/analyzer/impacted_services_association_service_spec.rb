# frozen_string_literal: true
require_relative '../../../../spec_helper'
RSpec.describe Cmdb::Requests::Analyzer::ImpactedServicesAssociationService do
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include Cmdb::ProductHelper
  include TicketHelper

  let(:ticket) { @account.tickets.incidents.first || create_ticket }
  let(:alert_id) { Faker::Number.number(digits: 8) }

  def create_assets(max_limit)
    create_config_item_list_without_call_back(max_limit, {ci_type_id: @account.ci_types.consumable, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable], requester_id: @agent.id })
  end

  def create_services(max_limit)
    create_config_item_list_without_call_back(max_limit, {ci_type_id: @account.ci_types.services, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id })
  end

  let(:asset_with_relationships) do

    assets = create_assets(2)
    services = create_services(4)

    # forming downstream relationships
    # assets0 - service1 - service3
    # assets1 - service0 - service2
    # all relations are connected with used by
    relationships = []
    last_relation_id = Faker::Number.number(digits: 8).to_i
    relationships << @account.ci_relationships.build(id: last_relation_id + 1, primary: services[1], secondary: assets[0], relationship_id: 3).attributes
    relationships << @account.ci_relationships.build(id: last_relation_id + 2, primary: services[3], secondary: services[1], relationship_id: 3).attributes
    relationships << @account.ci_relationships.build(id: last_relation_id + 3, primary: services[0], secondary: assets[1], relationship_id: 3).attributes
    relationships << @account.ci_relationships.build(id: last_relation_id + 4, primary: services[2], secondary: services[0], relationship_id: 3).attributes

    Cmdb::CiRelationship.import(relationships)
    { cmdb_items: assets, cmdb_services: services}
  end

  describe 'Associate Assets to ticket' do

    before do
      stub_const('Cmdb::CmdbConstants::CMDB_REQUEST_MAX_LIMIT', 4)
      allow_any_instance_of(Cmdb::Request).to receive(:push_to_central_v2?).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2?).and_return(false)
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:push_to_central_v2?).and_return(false)
    end

    it 'Automatically attach impacted services related to attached item' do
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: asset_with_relationships[:cmdb_items][0].id, event_information: { id: alert_id })
      expected_services = [asset_with_relationships[:cmdb_services][1].id, asset_with_relationships[:cmdb_services][3].id]
      ticket.cmdb_impacted_services.each do |service|
        expect(expected_services.include?(service.item_id)).to be(true)
        expect(service.added_by).to be(Cmdb::Request::ADDED_BY[:impacted_service_analyser])
      end
    end

    it 'Automatically attach impacted services related to attached item without reattaching existingly attached service' do
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: asset_with_relationships[:cmdb_items][0].id, event_information: { id: alert_id })
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: asset_with_relationships[:cmdb_items][1].id, event_information: { id: alert_id })
      expect(ticket.cmdb_impacted_services.count).to be(4)
    end

    it 'Adding a service propagates impacted services along with the attached service' do
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: asset_with_relationships[:cmdb_services][1].id, event_information: { id: alert_id })
      expect(ticket.cmdb_impacted_services.exists?({item_id: asset_with_relationships[:cmdb_services][1].id, added_by: Cmdb::Request::ADDED_BY[:impacted_service_analyser]})).to be(true)
    end

    it 'Add services only within limit' do
      asset_with_relationships[:cmdb_items].each do |item|
        described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: item.id, event_information: { id: alert_id })
      end
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', item_id: create_services(1)[0].id, event_information: { id: alert_id })
      expect(ticket.cmdb_impacted_services.count).to be(4)
    end
  end
end
