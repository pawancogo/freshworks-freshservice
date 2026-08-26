# frozen_string_literal: false
require 'spec_helper'

describe Itil::CommonTicketMethods do
  include TicketHelper
  include Itil::ProblemHelper
  include Itil::ChangeHelper
  include Itil::ModulesAssociationHelper
  it 'Check ticket tab without associations' do
    test_object = Object.new
    test_object.extend(Itil::CommonTicketMethods)
    allow(test_object).to receive(:current_account).and_return(Account.current)
    allow(test_object).to receive(:is_freshrelease_enabled).and_return(false)
    test_tkt = create_ticket
    test_object.safe_send(:show_tkt_associtaions_tab?, test_tkt)
  end

  it 'Check ticket tab with associations' do
    test_object = Object.new
    test_object.extend(Itil::CommonTicketMethods)
    allow(test_object).to receive(:is_freshrelease_enabled).and_return(false)
    allow(test_object).to receive(:current_account).and_return(Account.current)
    test_tkt = create_ticket
    problem = create_problem
    change = create_change
    map_itil_records(test_tkt, problem.id, :problem, :link)
    map_itil_records(problem, change.id, :change, :link)
    test_tkt.reload
    test_object.safe_send(:show_tkt_associtaions_tab?, test_tkt)
  end

  it 'Check ticket tab with related tickets associations' do
    test_object = Object.new
    test_object.extend(Itil::CommonTicketMethods)
    test_tkt = create_ticket
    allow(test_object).to receive(:current_account).and_return(Account.current)
    allow(test_object).to receive(:current_user).and_return(Account.current.users.first)
    allow(test_object).to receive(:view_tab_itil_ticket_path).and_return(@account.full_domain)
    allow(test_object).to receive(:ci_type_to_asset_type).and_return('export_data.ci_export.info')
    allow(test_object).to receive(:get_ticket_association_count).and_return(test_tkt.related_ticket_ids&.count)
    test_object.instance_variable_set(:@item, test_tkt)
    test_object.safe_send(:ticket_tab_entries)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:minor_ticket?).and_return(true)
    allow(test_object).to receive(:related_tickets_needed?).and_return(false)
    test_object.safe_send(:ticket_tab_entries)
  end

  it 'should include journey_request_id in associations when ESM journeys association is enabled' do
    test_object = Object.new
    test_object.extend(Ticket::TicketPrivateApiMethods)
    test_ticket = create_ticket
    test_object.instance_variable_set(:@item, test_ticket)
    allow(test_object).to receive(:current_account).and_return(Account.current)
    allow(test_object).to receive(:check_ba_access).and_return(true)
    allow(test_object).to receive(:is_freshrelease_enabled).and_return(false)
    allow(test_object).to receive(:associated_freshrelease_item_count).and_return(0)
    allow(test_object).to receive(:integrable_class).and_return('Helpdesk::Ticket')

    allow(Account.current).to receive(:features_included?).with(:itil_modules).and_return(true)
    allow(Account.current).to receive(:features_included?).with(:project).and_return(false)
    allow(Account.current).to receive(:features_included?).with(:purchase_order).and_return(false)

    allow(Account.current).to receive(:journeys_enabled?).and_return(true)
    allow(test_ticket).to receive(:service_request?).and_return(false)
    allow(test_ticket).to receive(:purchase_orders).and_return(double('PurchaseOrders', exclude_archived_ws: double('Relation', size: 0)))
    allow(test_ticket).to receive(:list_problems).and_return([])
    allow(test_ticket).to receive(:list_changes).and_return([])
    allow(test_ticket).to receive(:list_change_causes).and_return([])
    allow(test_ticket).to receive(:list_journey_requests).and_return([])

    result = test_object.send(:get_ticket_association_count)
    expect(test_ticket).to have_received(:list_journey_requests)
    expect(result).to eq(0)
  end

  it 'should not include journey_request_id in associations when ESM journeys association is disabled' do
    test_object = Object.new
    test_object.extend(Ticket::TicketPrivateApiMethods)
    test_ticket = create_ticket
    test_object.instance_variable_set(:@item, test_ticket)
    allow(test_object).to receive(:current_account).and_return(Account.current)
    allow(test_object).to receive(:check_ba_access).and_return(true)
    allow(test_object).to receive(:is_freshrelease_enabled).and_return(false)
    allow(test_object).to receive(:associated_freshrelease_item_count).and_return(0)
    allow(test_object).to receive(:integrable_class).and_return('Helpdesk::Ticket')
    allow(Account.current).to receive(:features_included?).with(:itil_modules).and_return(true)
    allow(Account.current).to receive(:features_included?).with(:project).and_return(false)
    allow(Account.current).to receive(:features_included?).with(:purchase_order).and_return(false)

    allow(Account.current).to receive(:journeys_enabled?).and_return(false)
    allow(test_ticket).to receive(:service_request?).and_return(false)
    allow(test_ticket).to receive(:purchase_orders).and_return(double('PurchaseOrders', exclude_archived_ws: double('Relation', size: 0)))
    allow(test_ticket).to receive(:list_problems).and_return([])
    allow(test_ticket).to receive(:list_changes).and_return([])
    allow(test_ticket).to receive(:list_change_causes).and_return([])
    allow(test_ticket).to receive(:list_journey_requests).and_return([])
    result = test_object.send(:get_ticket_association_count)
    expect(test_ticket).not_to have_received(:list_journey_requests)
    expect(result).to eq(0)
  end

  it 'should count journey request associations when present' do
    test_object = Object.new
    test_object.extend(Ticket::TicketPrivateApiMethods)
    test_ticket = create_ticket
    test_object.instance_variable_set(:@item, test_ticket)
    allow(test_object).to receive(:current_account).and_return(Account.current)
    allow(test_object).to receive(:check_ba_access).and_return(true)
    allow(test_object).to receive(:is_freshrelease_enabled).and_return(false)
    allow(test_object).to receive(:associated_freshrelease_item_count).and_return(0)
    allow(test_object).to receive(:integrable_class).and_return('Helpdesk::Ticket')
    allow(Account.current).to receive(:features_included?).with(:itil_modules).and_return(true)
    allow(Account.current).to receive(:features_included?).with(:project).and_return(false)
    allow(Account.current).to receive(:features_included?).with(:purchase_order).and_return(false)
    allow(Account.current).to receive(:journeys_enabled?).and_return(true)
    mock_journey_requests = [
      double('JourneyRequest', id: 1, name: 'Journey 1'),
    ]
    allow(test_ticket).to receive(:service_request?).and_return(false)
    allow(test_ticket).to receive(:purchase_orders).and_return(double('PurchaseOrders', exclude_archived_ws: double('Relation', size: 0)))
    allow(test_ticket).to receive(:list_problems).and_return([])
    allow(test_ticket).to receive(:list_changes).and_return([])
    allow(test_ticket).to receive(:list_change_causes).and_return([])
    allow(test_ticket).to receive(:list_journey_requests).and_return(mock_journey_requests)
    result = test_object.send(:get_ticket_association_count)
    expect(test_ticket).to have_received(:list_journey_requests)
    expect(result).to eq(1)
  end

  describe '#fetch_assets_count' do
    it 'returns early when cmdb feature is disabled' do
      test_object = Object.new.extend(Ticket::TicketPrivateApiMethods)
      test_ticket = create_ticket
      test_object.instance_variable_set(:@item, test_ticket)
      allow(test_object).to receive(:current_account).and_return(Account.current)
      allow(Account.current).to receive(:features_included?).with(:cmdb).and_return(false)

      test_object.send(:fetch_assets_count)

      expect(test_object.instance_variable_get(:@assets_count)).to be_nil
    end

    it 'sets assets_count when cmdb enabled and check_ba_access true' do
      test_object = Object.new.extend(Ticket::TicketPrivateApiMethods)
      test_ticket = create_ticket
      test_object.instance_variable_set(:@item, test_ticket)
      allow(test_object).to receive(:current_account).and_return(Account.current)
      allow(test_object).to receive(:current_user).and_return(Account.current.users.first)
      allow(Account.current).to receive(:features_included?).with(:cmdb).and_return(true)
      allow(test_object).to receive(:check_ba_access).and_return(true)
      allow(test_ticket).to receive(:config_items).and_return(double(exclude_archived_ws: double(size: 2)))
      allow(test_ticket).to receive(:respond_to?).with(:applications).and_return(false)
      allow(test_ticket).to receive(:loaner_service_request?).and_return(false)

      test_object.send(:fetch_assets_count)

      expect(test_object.instance_variable_get(:@assets_count)).to eq(2)
    end
  end
end
