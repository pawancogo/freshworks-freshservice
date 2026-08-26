# frozen_string_literal: true

require 'rails_helper'
require_relative 'approval_spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::Approval::ApprovalAction, type: :unit do
  include ApprovalSpecHelper

  let(:params) { approval_params }
  subject(:approval_action) { described_class.new(params: params) }

  let(:service_response) { mock_approval_service_success }

  before do
    stub_approval_dependencies
    allow(::Approval::ApprovalActionService).to receive(:call).and_return(service_response)
  end

  describe '#initialize' do
    it 'assigns params correctly' do
      expect(approval_action.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call' do
    context 'when approval action succeeds' do
      before do
        allow(approval_action).to receive(:save_approval_action).and_return(true)
      end

      it 'returns success response' do
        result = approval_action.call
        expect(result[:response_code]).to eq(200)
        expect(result[:response_data][:success]).to be true
        expect(result[:response_data][:actionId]).to eq('FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE')
      end
    end

    context 'when approval action fails' do
      before do
        allow(approval_action).to receive(:save_approval_action).and_return(false)
      end

      it 'returns failure response' do
        result = approval_action.call
        expect(result[:response_code]).to eq(400)
        expect(result[:response_data][:success]).to be false
        expect(result[:response_data][:actionId]).to eq('FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE')
        expect(result[:response_data][:error]).to be_present
      end
    end
  end

  describe '#save_approval_action' do
    let(:mock_service_response) { instance_double('ApprovalActionServiceResponse', success?: true) }

    before do
      allow(::Approval::ApprovalActionService).to receive(:call).and_return(mock_service_response)
    end

    it 'calls the approval service with correct parameters' do
      approval_action.send(:save_approval_action)

      expect(::Approval::ApprovalActionService).to have_received(:call).with(
        params: {
          id: 123,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:approved],
          remark: 'Test remark'
        },
        options: { client_type: :private, view: :private_index },
        action: :update_approval
      )
    end

    it 'returns true when service succeeds' do
      expect(approval_action.send(:save_approval_action)).to be true
    end

    context 'when service fails' do
      let(:mock_service_response) { instance_double('ApprovalActionServiceResponse', success?: false) }

      it 'returns false' do
        expect(approval_action.send(:save_approval_action)).to be false
      end
    end

    context 'when service raises an exception' do
      before do
        allow(::Approval::ApprovalActionService).to receive(:call).and_raise(StandardError, 'Service error')
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error and returns false' do
        result = approval_action.send(:save_approval_action)

        expect(Rails.logger).to have_received(:error).with("Error in ApprovalAction: Service error")
        expect(result).to be false
      end
    end
  end

  describe 'private methods' do
    it 'extracts action_id, approval_id, and remark correctly' do
      expect(approval_action.send(:action_id)).to eq('FS_SERVICE_BOT_SUPPORT_PORTAL_APPROVAL_APPROVE')
      expect(approval_action.send(:approval_id)).to eq(123)
      expect(approval_action.send(:remark)).to eq('Test remark')
    end

    describe '#action' do
      context 'for approve action' do
        it 'returns :approved' do
          expect(approval_action.send(:action)).to eq(:approved)
        end
      end

      context 'for reject action' do
        let(:params) { reject_approval_params }
        it 'returns :rejected' do
          expect(approval_action.send(:action)).to eq(:rejected)
        end
      end
    end
  end
end
