# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/slack_helper'

RSpec.describe Ocs::Slack::DmScopePreview::ResponseHandler, type: :serviceobject do
  include TicketHelper
  include Ocs::SlackHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'Slack preview notification response handler integration' do
    # Using dummy ticket ID for preview testing - no real ticket needed
    let(:dummy_ticket_display_id) { 87654 }
    let(:test_user) { add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id }) }

    let(:base_slack_response_params) do
      {
        ticket_display_id: dummy_ticket_display_id,
        action_id: 'acknowledge',
        performer_id: @agent.id,
        channel_type: 'slack',
        template: 'ticket_updated_notification',
        notification_type: 'preview'
      }
    end

    describe '#update_channel_with_error_details' do
      context 'when ticket_update_error is present' do
        let(:ticket_error_message) { 'Ticket update failed: validation error' }

        it 'should add error to params and call UpdateHook' do
          handler = described_class.new(base_slack_response_params)

          # Mock ticket_update_error method
          allow(handler).to receive(:ticket_update_error).and_return(ticket_error_message)

          # Expect UpdateHook to be called with error added to params
          expected_params = base_slack_response_params.merge(error: ticket_error_message)
          expect(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new).with(expected_params).and_call_original
          expect_any_instance_of(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:call).once.and_return(true)

          result = handler.send(:update_channel_with_error_details)
          expect(result).to be_truthy
        end

        it 'should modify params hash in-place using tap and add error field' do
          handler = described_class.new(base_slack_response_params)

          # Mock ticket_update_error method
          custom_error = 'Custom Slack update error message'
          allow(handler).to receive(:ticket_update_error).and_return(custom_error)

          # Capture the params passed to UpdateHook to verify line 18 behavior
          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          # This tests line 18: params.tap { |hsh| hsh[:error] = ticket_update_error }
          expect(captured_params).to have_key(:error)
          expect(captured_params[:error]).to eq(custom_error)
          expect(captured_params[:ticket_display_id]).to eq(dummy_ticket_display_id)
          expect(captured_params[:action_id]).to eq('acknowledge')
        end

        it 'should preserve original params while adding error' do
          handler = described_class.new(base_slack_response_params)

          error_message = 'Slack notification processing error'
          allow(handler).to receive(:ticket_update_error).and_return(error_message)

          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          # Verify all original params are preserved
          expect(captured_params[:ticket_display_id]).to eq(dummy_ticket_display_id)
          expect(captured_params[:action_id]).to eq('acknowledge')
          expect(captured_params[:performer_id]).to eq(@agent.id)
          expect(captured_params[:channel_type]).to eq('slack')
          expect(captured_params[:template]).to eq('ticket_updated_notification')
          expect(captured_params[:notification_type]).to eq('preview')

          # And error is added
          expect(captured_params[:error]).to eq(error_message)
        end
      end

      context 'when ticket_update_error returns different error types' do
        it 'should handle string error messages' do
          handler = described_class.new(base_slack_response_params)
          string_error = 'String error message from ticket update'
          allow(handler).to receive(:ticket_update_error).and_return(string_error)

          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          expect(captured_params[:error]).to eq(string_error)
        end

        it 'should handle complex error objects' do
          handler = described_class.new(base_slack_response_params)
          complex_error = {
            message: 'Slack webhook failed',
            code: 400,
            details: ['Invalid channel', 'Missing permissions']
          }
          allow(handler).to receive(:ticket_update_error).and_return(complex_error)

          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          expect(captured_params[:error]).to eq(complex_error)
        end

        it 'should handle numeric error codes' do
          handler = described_class.new(base_slack_response_params)
          numeric_error = 500
          allow(handler).to receive(:ticket_update_error).and_return(numeric_error)

          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          expect(captured_params[:error]).to eq(numeric_error)
        end
      end

      context 'when ticket_update_error returns nil or empty' do
        it 'should still add error key even when ticket_update_error returns nil' do
          handler = described_class.new(base_slack_response_params)
          allow(handler).to receive(:ticket_update_error).and_return(nil)

          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          # Line 18 will always add the error key, even if the value is nil
          expect(captured_params).to have_key(:error)
          expect(captured_params[:error]).to be_nil
        end

        it 'should add error key when ticket_update_error returns empty string' do
          handler = described_class.new(base_slack_response_params)
          allow(handler).to receive(:ticket_update_error).and_return('')

          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          expect(captured_params).to have_key(:error)
          expect(captured_params[:error]).to eq('')
        end
      end
    end

    describe 'integration with other ResponseHandler methods' do
      context 'when comparing update_channel_hook vs update_channel_with_error_details' do
        it 'should call regular UpdateHook without error modification in update_channel_hook' do
          handler = described_class.new(base_slack_response_params)

          # Expect UpdateHook to be called with original params (no error added)
          expect(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new).with(base_slack_response_params).and_call_original
          expect_any_instance_of(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:call).once.and_return(true)

          result = handler.send(:update_channel_hook)
          expect(result).to be_truthy
        end

        it 'should call UpdateHook with error modification in update_channel_with_error_details' do
          handler = described_class.new(base_slack_response_params)
          error_message = 'Test comparison error'
          allow(handler).to receive(:ticket_update_error).and_return(error_message)

          # Expect UpdateHook to be called with params that include error
          expected_params_with_error = base_slack_response_params.merge(error: error_message)
          expect(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new).with(expected_params_with_error).and_call_original
          expect_any_instance_of(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:call).once.and_return(true)

          result = handler.send(:update_channel_with_error_details)
          expect(result).to be_truthy
        end
      end
    end

    describe 'preview notification context with error handling' do
      context 'when used in preview notification flow with errors' do
        let(:preview_params_with_error_context) do
          base_slack_response_params.merge({
            notification_type: 'preview',
            user_scope: 'test'
          })
        end

        it 'should handle preview notification error scenarios' do
          handler = described_class.new(preview_params_with_error_context)
          preview_error = 'Preview notification validation failed'
          allow(handler).to receive(:ticket_update_error).and_return(preview_error)

          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          expect(captured_params[:error]).to eq(preview_error)
          expect(captured_params[:notification_type]).to eq('preview')
          expect(captured_params[:user_scope]).to eq('test')
        end
      end
    end

    describe 'error handling across different Slack actions' do
      it 'should work correctly with different action types and error combinations' do
        %w[acknowledge resolve escalate].each do |action|
          params = base_slack_response_params.merge(action_id: action)
          handler = described_class.new(params)

          action_specific_error = "Slack #{action} operation failed"
          allow(handler).to receive(:ticket_update_error).and_return(action_specific_error)

          captured_params = nil
          allow(Ocs::Slack::DmScopePreview::Message::UpdateHook).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Slack::DmScopePreview::Message::UpdateHook, call: true)
          end

          handler.send(:update_channel_with_error_details)

          expect(captured_params[:error]).to eq(action_specific_error)
          expect(captured_params[:action_id]).to eq(action)
        end
      end
    end
  end
end
