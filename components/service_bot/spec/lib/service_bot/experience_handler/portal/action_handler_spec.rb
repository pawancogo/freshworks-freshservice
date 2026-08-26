# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::ActionHandler, type: :unit do
  let(:params) do
    {
      action_id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE',
      data: {
        approvals: {
          id: 123,
          remark: 'Test remark'
        }
      },
      metadata: {
        conversation_id: 'conv-123',
        trace_id: 'trace-456'
      }
    }
  end

  subject(:action_handler) { described_class.new(params: params) }

  let(:mock_handler) { instance_double(ServiceBot::ExperienceHandler::Portal::Approval::ApprovalAction) }
  let(:mock_metrics) { instance_double(VirtualAgent::Metrics) }

  before do
    allow(ServiceBot::ExperienceHandler::Portal::Approval::ApprovalAction).to receive(:new).and_return(mock_handler)
    allow(mock_handler).to receive(:call).and_return({ success: true })
    allow(VirtualAgent::Metrics).to receive(:new).and_return(mock_metrics)
    allow(mock_metrics).to receive(:call)
  end

  describe '#initialize' do
    it 'assigns params correctly' do
      expect(action_handler.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call' do
    it 'tracks metrics and calls the appropriate handler' do
      result = action_handler.call

      expect(VirtualAgent::Metrics).to have_received(:new).with(
        type: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE',
        params: params,
        source: 'support_portal'
      )
      expect(mock_metrics).to have_received(:call)
      expect(ServiceBot::ExperienceHandler::Portal::Approval::ApprovalAction).to have_received(:new).with(params: params)
      expect(mock_handler).to have_received(:call)
      expect(result).to eq({ success: true })
    end
  end

  describe '#action_id' do
    it 'returns the action_id from params' do
      expect(action_handler.action_id).to eq('FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE')
    end
  end

  describe '#track_metrics' do
    it 'creates and calls VirtualAgent::Metrics with correct parameters' do
      action_handler.send(:track_metrics)

      expect(VirtualAgent::Metrics).to have_received(:new).with(
        type: 'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE',
        params: params,
        source: 'support_portal'
      )
      expect(mock_metrics).to have_received(:call)
    end
  end

  describe 'HANDLER constant' do
    it 'contains the expected handler mappings' do
      expected_handlers = {
        'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE' => ServiceBot::ExperienceHandler::Portal::Approval::ApprovalAction,
        'FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_REJECT' => ServiceBot::ExperienceHandler::Portal::Approval::ApprovalAction,
        'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_YES' => ServiceBot::ExperienceHandler::Portal::Feedback,
        'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_SUPPORT_PORTAL_NO' => ServiceBot::ExperienceHandler::Portal::Feedback,
        'FS_SERVICE_BOT_SUPPORT_PORTAL_SEARCH' => ServiceBot::ExperienceHandler::Portal::Search,
        'FS_SERVICE_BOT_SUPPORT_PORTAL_PLACE_SERVICE_REQUEST' => ServiceBot::ExperienceHandler::Portal::ServiceRequest::PlaceServiceRequest,
        'FS_SERVICE_BOT_SUPPORT_PORTAL_EDIT_SERVICE_REQUEST' => ServiceBot::ExperienceHandler::Portal::ServiceRequest::PlaceRequestedItem,
        'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_TICKETS' => ServiceBot::ExperienceHandler::Portal::ShowAllTickets,
        'FS_SERVICE_BOT_SUPPORT_PORTAL_ALL_APPROVALS' => ServiceBot::ExperienceHandler::Portal::ShowAllApprovals,
        'FS_SERVICE_BOT_SUPPORT_PORTAL_RAISE_A_TICKET' => ServiceBot::ExperienceHandler::Portal::RaiseTicket
      }

      expected_handlers.each do |action_id, expected_handler_class|
        expect(described_class::HANDLER[action_id]).to eq(expected_handler_class)
      end
    end
  end

  context 'with different action types' do
    let(:params) do
      {
        action_id: 'FS_SERVICE_BOT_SUPPORT_PORTAL_SEARCH',
        data: { query: 'test search' }
      }
    end

    let(:mock_search_handler) { instance_double(ServiceBot::ExperienceHandler::Portal::Search) }

    before do
      allow(ServiceBot::ExperienceHandler::Portal::Search).to receive(:new).and_return(mock_search_handler)
      allow(mock_search_handler).to receive(:call).and_return({ success: true })
    end

    it 'calls the correct handler for search action' do
      action_handler.call

      expect(ServiceBot::ExperienceHandler::Portal::Search).to have_received(:new).with(params: params)
      expect(mock_search_handler).to have_received(:call)
    end
  end
end
