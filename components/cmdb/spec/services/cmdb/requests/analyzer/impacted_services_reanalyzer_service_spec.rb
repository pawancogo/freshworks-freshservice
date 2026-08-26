# frozen_string_literal: true
require_relative '../../../../spec_helper'
RSpec.describe Cmdb::Requests::Analyzer::ImpactedServicesReanalyzerService do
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

  def build_ticket_association(ticket, association_type, attributes)
    attributes_hash = {}
    # Populate the hash with column names and placeholder values
    ticket.send(association_type).column_names.each do |column_name|
      attributes_hash[column_name] = attributes[column_name.to_sym]
    end
    attributes_hash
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

  describe 'dissociate Assets/services from ticket' do

    before do
      stub_const('Cmdb::CmdbConstants::CMDB_REQUEST_MAX_LIMIT', 4)
      allow_any_instance_of(Cmdb::Request).to receive(:push_to_central_v2?).and_return(false)
      allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2?).and_return(false)
      allow_any_instance_of(Cmdb::ConfigItem).to receive(:push_to_central_v2?).and_return(false)
    end

    it 'Automatically dissociate impacted services related to attached item' do
      Sidekiq::Testing.inline! do
        ticket.cmdb_requests.create!({item_id: asset_with_relationships[:cmdb_items][0].id})
      end
      ticket.cmdb_requests.find_by(item_id: asset_with_relationships[:cmdb_items][0].id).delete
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', event_information: { id: alert_id })
      expect(ticket.cmdb_impacted_services.count).to be(0)
    end

    it 'Automatically recompute impacted services related to attached item' do
      requests = []
      asset_with_relationships[:cmdb_items].each do |item|
        requests << build_ticket_association(ticket, :cmdb_requests, { id: Faker::Number.number(digits: 8), item_id: item.id, item_type: 1, account_id: @account.id, requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', added_by: Cmdb::Request::ADDED_BY[:user]})
      end
      Cmdb::Request.import(requests)
      ticket.cmdb_requests.find_by(item_id: asset_with_relationships[:cmdb_items][0].id).delete
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', event_information: { id: alert_id })
      expect(ticket.cmdb_impacted_services.count).to be(2)
    end

    it 'Automatically reanalyze all asset/service when an asset/service is removed' do
      requests = []
      create_services(3).each do |service|
        requests << build_ticket_association(ticket, :cmdb_impacted_services, { id: Faker::Number.number(digits: 8), item_id: service.id, item_type: 3, account_id: @account.id, requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', added_by: Cmdb::Request::ADDED_BY[:impacted_service_analyser]})
      end
      requests << build_ticket_association(ticket, :cmdb_impacted_services, { id: Faker::Number.number(digits: 8), item_id: create_services(1)[0].id, item_type: 3, account_id: @account.id, requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', added_by: Cmdb::Request::ADDED_BY[:user]})
      asset_with_relationships[:cmdb_items].each do |item|
        requests << build_ticket_association(ticket, :cmdb_requests, { id: Faker::Number.number(digits: 8), item_id: item.id, item_type: 1, account_id: @account.id, requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', added_by: Cmdb::Request::ADDED_BY[:user]})
      end
      Cmdb::Request.import(requests)
      ticket.cmdb_impacted_services.find_by(added_by: Cmdb::Request::ADDED_BY[:user]).delete
      described_class.call(requestable_id: ticket.id, requestable_type: 'Helpdesk::Ticket', event_information: { id: alert_id })
      expected_services = [
                            asset_with_relationships[:cmdb_services][0].id,
                            asset_with_relationships[:cmdb_services][1].id,
                            asset_with_relationships[:cmdb_services][2].id,
                            asset_with_relationships[:cmdb_services][3].id
                          ]
      ticket.cmdb_impacted_services.reload.each do |service|
        expect(expected_services.include?(service.item_id)).to be(true)
      end
    end
  end
end
