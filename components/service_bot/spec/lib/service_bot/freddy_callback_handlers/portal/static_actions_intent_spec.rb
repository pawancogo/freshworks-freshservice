# frozen_string_literal: true

require 'spec_helper'
require_relative 'portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::StaticActionsIntent, type: :unit do
  include PortalIntentParamsHelper

  describe '#call' do
    it 'delegates to ReportIncident handler' do
      params = report_incident_params
      handler_instance = double('ReportIncident')

      expect(ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ReportIncident)
        .to receive(:new).with(params: params).and_return(handler_instance)
      expect(handler_instance).to receive(:call)

      described_class.new(params: params).call
    end

    it 'delegates to ShowSpecificTicket handler' do
      params = show_specific_ticket_params
      handler_instance = double('ShowSpecificTicket')

      expect(ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowSpecificTicket)
        .to receive(:new).with(params: params).and_return(handler_instance)
      expect(handler_instance).to receive(:call)

      described_class.new(params: params).call
    end

    it 'delegates to ShowMyTickets handler' do
      params = show_my_tickets_params
      handler_instance = double('ShowMyTickets')

      expect(ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyTickets)
        .to receive(:new).with(params: params).and_return(handler_instance)
      expect(handler_instance).to receive(:call)

      described_class.new(params: params).call
    end

    it 'delegates to ShowMyApprovals handler' do
      params = show_my_approvals_params
      handler_instance = double('ShowMyApprovals')

      expect(ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyApprovals)
        .to receive(:new).with(params: params).and_return(handler_instance)
      expect(handler_instance).to receive(:call)

      described_class.new(params: params).call
    end
  end
end
