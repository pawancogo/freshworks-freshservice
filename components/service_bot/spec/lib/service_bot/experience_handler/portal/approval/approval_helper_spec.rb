# frozen_string_literal: true

require 'rails_helper'
require_relative 'approval_spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Portal::Approval::ApprovalHelper, type: :unit do
  include ApprovalSpecHelper

  let(:dummy_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Portal::Approval::ApprovalHelper

      def initialize(params)
        @params = params
        @approval_resp = nil
      end

      def action
        :approved
      end

      def approval_id
        123
      end
    end
  end

  let(:params) { approval_params }
  subject(:helper_instance) { dummy_class.new(params) }

  let(:approval_response) { mock_approval_response }

  before do
    helper_instance.instance_variable_set(:@approval_resp, approval_response)
  end

  describe '#approval_error_message' do
    it 'extracts the first error message from the response' do
      expect(helper_instance.approval_error_message).to eq('test error')
    end

    context 'when @approval_resp is nil' do
      before do
        helper_instance.instance_variable_set(:@approval_resp, nil)
      end

      it 'returns nil' do
        expect(helper_instance.approval_error_message).to be_nil
      end
    end

    context 'when response has no errors' do
      let(:approval_response) { instance_double('ApprovalResponse', response: { errors: [] }) }

      it 'returns nil' do
        expect(helper_instance.approval_error_message).to be_nil
      end
    end

    context 'when response has nil errors' do
      let(:approval_response) { instance_double('ApprovalResponse', response: { errors: nil }) }

      it 'returns nil' do
        expect(helper_instance.approval_error_message).to be_nil
      end
    end

    context 'when response is nil' do
      let(:approval_response) { instance_double('ApprovalResponse', response: nil) }

      it 'returns nil' do
        expect(helper_instance.approval_error_message).to be_nil
      end
    end

    context 'when response has multiple errors' do
      let(:approval_response) do
        instance_double('ApprovalResponse', response: {
          errors: [
            { message: 'first error' },
            { message: 'second error' },
            { message: 'third error' }
          ]
        })
      end

      it 'returns only the first error message' do
        expect(helper_instance.approval_error_message).to eq('first error')
      end
    end

    context 'when error object has no message key' do
      let(:approval_response) do
        instance_double('ApprovalResponse', response: {
          errors: [{ code: 'ERROR_CODE' }]
        })
      end

      it 'returns nil' do
        expect(helper_instance.approval_error_message).to be_nil
      end
    end

    context 'when error message is an empty string' do
      let(:approval_response) do
        instance_double('ApprovalResponse', response: {
          errors: [{ message: '' }]
        })
      end

      it 'returns empty string' do
        expect(helper_instance.approval_error_message).to eq('')
      end
    end
  end

  describe '#approval_already_completed?' do
    context 'when error is approval_already_completed' do
      let(:approval_response) { mock_approval_already_completed_response }

      it 'returns true' do
        expect(helper_instance.approval_already_completed?).to be true
      end
    end

    context 'when error is something else' do
      it 'returns false' do
        expect(helper_instance.approval_already_completed?).to be false
      end
    end

    context 'when approval_error_message returns nil' do
      before do
        allow(helper_instance).to receive(:approval_error_message).and_return(nil)
      end

      it 'returns false' do
        expect(helper_instance.approval_already_completed?).to be false
      end
    end

    context 'when approval_error_message returns empty string' do
      before do
        allow(helper_instance).to receive(:approval_error_message).and_return('')
      end

      it 'returns false' do
        expect(helper_instance.approval_already_completed?).to be false
      end
    end

    context 'when error message has different casing' do
      before do
        allow(helper_instance).to receive(:approval_error_message).and_return('Approval_Already_Completed')
      end

      it 'returns false (case sensitive comparison)' do
        expect(helper_instance.approval_already_completed?).to be false
      end
    end

    context 'when error message contains approval_already_completed as substring' do
      before do
        allow(helper_instance).to receive(:approval_error_message).and_return('error: approval_already_completed for this ticket')
      end

      it 'returns false (exact match required)' do
        expect(helper_instance.approval_already_completed?).to be false
      end
    end

    context 'when @approval_resp is nil' do
      before do
        helper_instance.instance_variable_set(:@approval_resp, nil)
      end

      it 'returns false' do
        expect(helper_instance.approval_already_completed?).to be false
      end
    end
  end

  describe '#current_approval_status' do
    context 'when approval object exists with valid status' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'approved'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('approved').and_return('Approved')
      end

      it 'returns the translated approval status in lowercase' do
        expect(helper_instance.current_approval_status).to eq('approved')
      end
    end

    context 'when approval method returns nil' do
      before do
        allow(helper_instance).to receive(:approval).and_return(nil)
      end

      it 'raises NoMethodError when approval is nil' do
        expect { helper_instance.current_approval_status }.to raise_error(NoMethodError, /undefined method 'approval_status' for nil/)
      end
    end

    context 'when approval object exists but approval_status is nil' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: nil))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with(nil).and_return(nil)
      end

      it 'raises NoMethodError when translate_status_by_key returns nil' do
        expect { helper_instance.current_approval_status }.to raise_error(NoMethodError, /undefined method 'downcase' for nil/)
      end
    end

    context 'when approval object exists but approval_status is empty string' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: ''))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('').and_return('')
      end

      it 'returns empty string when approval_status is empty string' do
        expect(helper_instance.current_approval_status).to eq('')
      end
    end

    context 'when approval object exists with rejected status' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'rejected'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('rejected').and_return('Rejected')
      end

      it 'returns the translated rejected status in lowercase' do
        expect(helper_instance.current_approval_status).to eq('rejected')
      end
    end

    context 'when approval object exists with requested status' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'requested'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('requested').and_return('Requested')
      end

      it 'returns the translated requested status in lowercase' do
        expect(helper_instance.current_approval_status).to eq('requested')
      end
    end

    context 'when approval object exists with cancelled status' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'cancelled'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('cancelled').and_return('Cancelled')
      end

      it 'returns the translated cancelled status in lowercase' do
        expect(helper_instance.current_approval_status).to eq('cancelled')
      end
    end

    context 'when translate_status_by_key returns nil' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'unknown_status'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('unknown_status').and_return(nil)
      end

      it 'raises NoMethodError when translation returns nil' do
        expect { helper_instance.current_approval_status }.to raise_error(NoMethodError, /undefined method 'downcase' for nil/)
      end
    end

    context 'when translate_status_by_key returns empty string' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'empty_status'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('empty_status').and_return('')
      end

      it 'returns empty string when translation returns empty string' do
        expect(helper_instance.current_approval_status).to eq('')
      end
    end

    context 'when translate_status_by_key returns mixed case string' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'mixed_case'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('mixed_case').and_return('MiXeD CaSe')
      end

      it 'returns the translated status in lowercase' do
        expect(helper_instance.current_approval_status).to eq('mixed case')
      end
    end

    context 'when translate_status_by_key returns string with special characters' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'special_status'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('special_status').and_return('Special-Status_With@Symbols')
      end

      it 'returns the translated status in lowercase' do
        expect(helper_instance.current_approval_status).to eq('special-status_with@symbols')
      end
    end

    context 'when translate_status_by_key returns whitespace only' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'whitespace_status'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('whitespace_status').and_return('   ')
      end

      it 'returns the whitespace string in lowercase' do
        expect(helper_instance.current_approval_status).to eq('   ')
      end
    end

    context 'when approval object raises an error on approval_status access' do
      before do
        error_approval = double('Approval')
        allow(error_approval).to receive(:approval_status).and_raise(StandardError, 'Database error')
        allow(helper_instance).to receive(:approval).and_return(error_approval)
      end

      it 'raises the error' do
        expect { helper_instance.current_approval_status }.to raise_error(StandardError, 'Database error')
      end
    end

    context 'when translate_status_by_key raises an error' do
      before do
        allow(helper_instance).to receive(:approval).and_return(double(approval_status: 'error_status'))
        allow(::Itil::Approval).to receive(:translate_status_by_key).with('error_status').and_raise(StandardError, 'Translation error')
      end

      it 'raises the error' do
        expect { helper_instance.current_approval_status }.to raise_error(StandardError, 'Translation error')
      end
    end
  end

  # Test for line 29: approval_status method
  describe '#approval_status' do
    context 'when approval_peer_responded? returns true' do
      let(:chain_status) { 'approved' }
      let(:mock_chain) { double('Chain', status: chain_status) }
      let(:mock_group) { double('Group', status: ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]) }
      let(:mock_approval) do
        double('Approval',
          approval_status: ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded],
          group: mock_group,
          chain: mock_chain
        )
      end

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns approval_level_status (line 29 - true branch)' do
        result = helper_instance.send(:approval_status)
        expect(result).to eq(chain_status)
      end

      it 'calls approval_level_status instead of approval.approval_status' do
        expect(helper_instance).to receive(:approval_level_status).and_call_original
        result = helper_instance.send(:approval_status)
        expect(result).to eq(chain_status)
      end
    end

    context 'when approval_peer_responded? returns false' do
      let(:approval_status_value) { 'approved' }
      let(:mock_group) { double('Group', status: 'approved') }
      let(:mock_approval) do
        double('Approval',
          approval_status: approval_status_value,
          group: mock_group
        )
      end

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns approval.approval_status (line 29 - false branch)' do
        result = helper_instance.send(:approval_status)
        expect(result).to eq(approval_status_value)
      end

      it 'does not call approval_level_status' do
        expect(helper_instance).not_to receive(:approval_level_status)
        helper_instance.send(:approval_status)
      end
    end

    context 'when approval_status is memoized' do
      let(:mock_approval) { double('Approval', approval_status: 'approved').as_null_object }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'caches the result and does not recalculate' do
        # Call the method twice
        first_call = helper_instance.send(:approval_status)
        second_call = helper_instance.send(:approval_status)

        # Both calls should return the same value
        expect(first_call).to eq(second_call)
        expect(first_call).to eq('approved')

        # approval.approval_status should only be called once due to memoization in approval_peer_responded?
        # The @_approval_status memoization caches the final result
      end

      it 'uses memoization instance variable' do
        # First call sets @_approval_status
        helper_instance.send(:approval_status)
        expect(helper_instance.instance_variable_get(:@_approval_status)).not_to be_nil

        # Second call should use cached value
        cached_value = helper_instance.instance_variable_get(:@_approval_status)
        second_call = helper_instance.send(:approval_status)
        expect(second_call).to eq(cached_value)
      end
    end
  end

  # Test for line 37: approval_group_peer_responded? method
  describe '#approval_group_peer_responded?' do
    let(:peer_responded_status) { ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded] }

    context 'when approval.group.status equals peer_responded' do
      let(:mock_group) { double('Group', status: peer_responded_status) }
      let(:mock_approval) { double('Approval', group: mock_group) }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns true (line 37 - true branch)' do
        expect(helper_instance.send(:approval_group_peer_responded?)).to be true
      end
    end

    context 'when approval.group.status does not equal peer_responded' do
      let(:mock_group) { double('Group', status: 'approved') }
      let(:mock_approval) { double('Approval', group: mock_group) }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns false (line 37 - false branch)' do
        expect(helper_instance.send(:approval_group_peer_responded?)).to be false
      end
    end

    context 'when approval.group.status is rejected' do
      let(:mock_group) { double('Group', status: 'rejected') }
      let(:mock_approval) { double('Approval', group: mock_group) }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns false' do
        expect(helper_instance.send(:approval_group_peer_responded?)).to be false
      end
    end

    context 'when approval.group.status is requested' do
      let(:mock_group) { double('Group', status: 'requested') }
      let(:mock_approval) { double('Approval', group: mock_group) }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns false' do
        expect(helper_instance.send(:approval_group_peer_responded?)).to be false
      end
    end

    context 'when approval.group is nil' do
      let(:mock_approval) { double('Approval', group: nil) }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'raises NoMethodError' do
        expect { helper_instance.send(:approval_group_peer_responded?) }.to raise_error(NoMethodError)
      end
    end
  end

  # Test for line 41: approval_level_status method
  describe '#approval_level_status' do
    context 'when approval_group_peer_responded? returns true' do
      let(:chain_status) { 'approved' }
      let(:mock_chain) { double('Chain', status: chain_status) }
      let(:mock_group) { double('Group', status: ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]) }
      let(:mock_approval) do
        double('Approval',
          group: mock_group,
          chain: mock_chain
        )
      end

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns approval.chain.status (line 41 - true branch)' do
        result = helper_instance.send(:approval_level_status)
        expect(result).to eq(chain_status)
      end

      it 'does not return approval.group.status' do
        result = helper_instance.send(:approval_level_status)
        expect(result).not_to eq(mock_group.status)
      end
    end

    context 'when approval_group_peer_responded? returns false' do
      let(:group_status) { 'approved' }
      let(:mock_chain) { double('Chain', status: 'requested') }
      let(:mock_group) { double('Group', status: group_status) }
      let(:mock_approval) do
        double('Approval',
          group: mock_group,
          chain: mock_chain
        )
      end

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns approval.group.status (line 41 - false branch)' do
        result = helper_instance.send(:approval_level_status)
        expect(result).to eq(group_status)
      end

      it 'does not return approval.chain.status' do
        result = helper_instance.send(:approval_level_status)
        expect(result).not_to eq(mock_chain.status)
      end
    end

    context 'when approval.group.status is rejected' do
      let(:group_status) { 'rejected' }
      let(:mock_chain) { double('Chain', status: 'approved') }
      let(:mock_group) { double('Group', status: group_status) }
      let(:mock_approval) do
        double('Approval',
          group: mock_group,
          chain: mock_chain
        )
      end

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns group status when not peer_responded' do
        result = helper_instance.send(:approval_level_status)
        expect(result).to eq(group_status)
      end
    end

    context 'when approval.chain is nil' do
      let(:mock_group) { double('Group', status: ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded]) }
      let(:mock_approval) do
        double('Approval',
          group: mock_group,
          chain: nil
        )
      end

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'raises NoMethodError when trying to access chain.status' do
        expect { helper_instance.send(:approval_level_status) }.to raise_error(NoMethodError)
      end
    end

    context 'when approval.group is nil' do
      let(:mock_approval) { double('Approval', group: nil, chain: double('Chain', status: 'approved')) }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'raises NoMethodError when trying to access group.status' do
        expect { helper_instance.send(:approval_level_status) }.to raise_error(NoMethodError)
      end
    end
  end

  # Test for line 33: approval_peer_responded? method
  describe '#approval_peer_responded?' do
    let(:peer_responded_status) { ::Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded] }

    context 'when approval.approval_status equals peer_responded' do
      let(:mock_approval) { double('Approval', approval_status: peer_responded_status) }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns true' do
        expect(helper_instance.send(:approval_peer_responded?)).to be true
      end
    end

    context 'when approval.approval_status does not equal peer_responded' do
      let(:mock_approval) { double('Approval', approval_status: 'approved') }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns false' do
        expect(helper_instance.send(:approval_peer_responded?)).to be false
      end
    end

    context 'when approval.approval_status is rejected' do
      let(:mock_approval) { double('Approval', approval_status: 'rejected') }

      before do
        allow(helper_instance).to receive(:approval).and_return(mock_approval)
      end

      it 'returns false' do
        expect(helper_instance.send(:approval_peer_responded?)).to be false
      end
    end

    context 'when approval is nil' do
      before do
        allow(helper_instance).to receive(:approval).and_return(nil)
      end

      it 'raises NoMethodError' do
        expect { helper_instance.send(:approval_peer_responded?) }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#approvable' do
    let(:mock_approvable) { double('Approvable') }
    let(:mock_approval) { double('Approval', approvable: mock_approvable) }

    before do
      allow(helper_instance).to receive(:approval).and_return(mock_approval)
    end

    it 'returns the approvable object' do
      expect(helper_instance.approvable).to eq(mock_approvable)
    end

    it 'caches the approvable object' do
      # Call twice to test memoization
      first_call = helper_instance.approvable
      second_call = helper_instance.approvable

      expect(first_call).to eq(second_call)
      expect(mock_approval).to have_received(:approvable).once
    end

    context 'when approval returns nil' do
      before do
        allow(helper_instance).to receive(:approval).and_return(nil)
      end

      it 'raises NoMethodError' do
        expect { helper_instance.approvable }.to raise_error(NoMethodError)
      end
    end

    context 'when approvable is nil' do
      let(:mock_approval) { double('Approval', approvable: nil) }

      it 'returns nil' do
        expect(helper_instance.approvable).to be_nil
      end
    end
  end

  describe '#approval' do
    let(:mock_approval) { double('Approval') }
    let(:mock_service_handler) { double('ServiceHandler', approval: mock_approval) }

    before do
      allow(::ServiceBot::Approval::ServiceHandler).to receive(:new)
        .with(approval_id: 123)
        .and_return(mock_service_handler)
    end

    it 'returns the approval object' do
      expect(helper_instance.approval).to eq(mock_approval)
    end
  end

  describe '#human_display_id' do
    before do
      allow(helper_instance).to receive(:approvable).and_return(double(human_display_id: 'TICKET-123'))
    end

    it 'returns the human display id' do
      expect(helper_instance.human_display_id).to eq('TICKET-123')
    end
  end

  describe '#approval_completed_message' do
    before do
      allow(helper_instance).to receive(:human_display_id).and_return('TICKET-123')
      allow(helper_instance).to receive(:current_approval_status).and_return('approved')
      allow(::I18n).to receive(:t).with('integrations.portal_template.approval_already_completed',
                                     human_display_id: 'TICKET-123',
                                     status: 'approved')
        .and_return('Approval for **TICKET-123** was **approved** already')
    end

    it 'returns the dynamic approval completed message' do
      expect(helper_instance.approval_completed_message).to eq('Approval for **TICKET-123** was **approved** already')
    end
  end

  describe '#error_details' do
    context 'when approval is already completed' do
      before { allow(helper_instance).to receive(:approval_already_completed?).and_return(true) }
      before { allow(helper_instance).to receive(:approval_completed_message).and_return('Approval completed message') }

      it 'returns specific already completed error details' do
        expect(helper_instance.error_details).to eq([
          'approval_already_completed',
          'Approval completed message',
          409
        ])
      end
    end

    context 'when approval fails for other reasons' do
      before { allow(helper_instance).to receive(:approval_already_completed?).and_return(false) }

      it 'returns generic failure details' do
        expect(helper_instance.error_details).to eq([
          'approval_action_failed',
          'Failed to take action on the approval',
          400
        ])
      end
    end
  end

  describe '#success_response' do
    let(:mock_success) { mock_success_response }

    before do
      stub_response_classes
      allow(ServiceBot::ExperienceHandler::Portal::Response).to receive(:new).and_return(mock_success)
    end

    it 'builds a success response with message and metadata' do
      result = helper_instance.success_response

      expect(ServiceBot::ExperienceHandler::Portal::Response).to have_received(:new).with(
        params,
        data: {
          message: 'Approval approved successfully',
          approval_id: 123,
          action: :approved
        }
      )
      expect(mock_success).to have_received(:call)
      expect(result).to eq({ success: true })
    end
  end

  describe '#failure_response' do
    let(:mock_failure) { mock_failure_response }

    before do
      allow(helper_instance).to receive(:error_details).and_return(['test_error', 'Test message', 400])
      stub_response_classes
      allow(ServiceBot::ExperienceHandler::Portal::Response).to receive(:new).and_return(mock_failure)
    end

    it 'builds a failure response with error details' do
      result = helper_instance.failure_response

      expect(ServiceBot::ExperienceHandler::Portal::Response).to have_received(:new).with(
        params,
        error: {
          code: 'test_error',
          message: 'Test message'
        },
        response_code: 400
      )
      expect(mock_failure).to have_received(:call)
      expect(result).to eq({ success: false })
    end
  end
end
