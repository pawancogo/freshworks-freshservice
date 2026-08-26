# frozen_string_literal: true

require_relative '../../../../../spec_helper'
require_relative '../../../../../helpers/ocs/teams_helper'

RSpec.describe Ocs::MsTeams::DmScopePreview::Message::UpdateHook, type: :serviceobject do
  include TicketHelper
  include Ocs::TeamsHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'MS Teams preview notification update hook integration' do
    # Using dummy ticket ID for preview testing - no real ticket needed
    let(:dummy_ticket_display_id) { 65432 }
    let(:test_user) { add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id }) }

    let(:base_teams_update_params) do
      {
        ticket_display_id: dummy_ticket_display_id,
        action_id: 'acknowledge',
        performer_id: @agent.id,
        performer_action_reply_to_id: 'teams_reply_id_123',
        channel_type: 'ms_teams',
        template: 'ticket_updated_notification',
        notification_type: 'preview'
      }
    end

    describe '#template_params' do
      context 'when params[:error] is not present' do
        let(:update_hook) { described_class.new(base_teams_update_params) }

        it 'should not include error key in template params' do
          captured_params = nil
          allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
          end

          update_hook.send(:template_params)

          # Verify that error key is NOT present when no error in params
          expect(captured_params).not_to have_key(:error)
          expect(captured_params[:ticket_display_id]).to eq(dummy_ticket_display_id)
          expect(captured_params[:action_id]).to eq('acknowledge')
        end

        it 'should call TestTemplateParamsBuilder with channel template params without error' do
          expect(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new).with(
            hash_not_including(:error)
          ).and_call_original

          expect_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:ticket_updated_params).and_return({})

          update_hook.send(:template_params)
        end
      end

      context 'when params[:error] is present' do
        let(:error_message) { 'MS Teams error occurred during update' }
        let(:params_with_error) do
          base_teams_update_params.merge({
            error: error_message
          })
        end
        let(:update_hook_with_error) { described_class.new(params_with_error) }

        it 'should include error key in template params when error is present' do
          # Mock TestTemplateParamsBuilder to capture the parameters
          captured_params = nil
          allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
          end

          update_hook_with_error.send(:template_params)

          # This tests line 12: hsh[:error] = params[:error] if params[:error]
          expect(captured_params).to have_key(:error)
          expect(captured_params[:error]).to eq(error_message)
          expect(captured_params[:ticket_display_id]).to eq(dummy_ticket_display_id)
          expect(captured_params[:action_id]).to eq('acknowledge')
        end

        it 'should call TestTemplateParamsBuilder with error included in channel template params' do
          expect(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new).with(
            hash_including(error: error_message)
          ).and_call_original

          expect_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:ticket_updated_params).and_return({})

          update_hook_with_error.send(:template_params)
        end

        it 'should preserve error message exactly as provided in params' do
          custom_error = 'MS Teams custom validation error message'
          params_with_custom_error = base_teams_update_params.merge({ error: custom_error })
          update_hook_custom = described_class.new(params_with_custom_error)

          captured_params = nil
          allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
          end

          update_hook_custom.send(:template_params)

          expect(captured_params[:error]).to eq(custom_error)
        end
      end

      context 'when params[:error] is falsy' do
        it 'should not include error key when error is nil' do
          params_with_nil_error = base_teams_update_params.merge({ error: nil })
          update_hook = described_class.new(params_with_nil_error)

          captured_params = nil
          allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
          end

          update_hook.send(:template_params)

          # Line 12 condition should be false when error is nil
          expect(captured_params).not_to have_key(:error)
        end

        it 'should include error key when error is empty string' do
          params_with_empty_error = base_teams_update_params.merge({ error: '' })
          update_hook = described_class.new(params_with_empty_error)

          captured_params = nil
          allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
          end

          update_hook.send(:template_params)

          # Line 12: Since params[:error] is '' (truthy in Ruby), condition is true, error should be included
          expect(captured_params).to have_key(:error)
          expect(captured_params[:error]).to eq('')
        end

        it 'should not include error key when error is false' do
          params_with_false_error = base_teams_update_params.merge({ error: false })
          update_hook = described_class.new(params_with_false_error)

          captured_params = nil
          allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
          end

          update_hook.send(:template_params)

          # Line 12 condition should be false when error is false
          expect(captured_params).not_to have_key(:error)
        end
      end
    end

    describe 'preview notification integration with error handling' do
      context 'when error occurs during preview notification' do
        let(:preview_error_params) do
          base_teams_update_params.merge({
            error: 'MS Teams preview notification failed validation',
            notification_type: 'preview'
          })
        end

        it 'should handle error in preview notification context' do
          update_hook = described_class.new(preview_error_params)

          # Mock the template builder
          mock_params = {
            ticket_display_id: dummy_ticket_display_id,
            action_id: 'acknowledge',
            error: 'MS Teams preview notification failed validation'
          }

          expect(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new).with(
            hash_including(error: 'MS Teams preview notification failed validation')
          ).and_return(
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: mock_params)
          )

          result = update_hook.send(:template_params)
          expect(result).to eq(mock_params)
        end
      end

      context 'when no error in preview notification' do
        it 'should handle normal preview notification flow without error' do
          update_hook = described_class.new(base_teams_update_params)

          # Mock the template builder
          mock_params = {
            ticket_display_id: dummy_ticket_display_id,
            action_id: 'acknowledge'
          }

          expect(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new).with(
            hash_not_including(:error)
          ).and_return(
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: mock_params)
          )

          result = update_hook.send(:template_params)
          expect(result).to eq(mock_params)
        end
      end
    end

    describe 'error propagation in different MS Teams scenarios' do
      it 'should handle complex error objects' do
        complex_error = {
          message: 'MS Teams validation failed',
          code: 422,
          details: ['Field is required', 'Invalid teams channel']
        }
        params_with_complex_error = base_teams_update_params.merge({ error: complex_error })
        update_hook = described_class.new(params_with_complex_error)

        captured_params = nil
        allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
          captured_params = params
          instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
        end

        update_hook.send(:template_params)

        expect(captured_params[:error]).to eq(complex_error)
      end

      it 'should handle numeric error codes' do
        numeric_error = 500
        params_with_numeric_error = base_teams_update_params.merge({ error: numeric_error })
        update_hook = described_class.new(params_with_numeric_error)

        captured_params = nil
        allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
          captured_params = params
          instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
        end

        update_hook.send(:template_params)

        expect(captured_params[:error]).to eq(numeric_error)
      end

      it 'should work correctly with different MS Teams actions' do
        %w[acknowledge resolve escalate].each do |action|
          error_message = "MS Teams #{action} operation failed"
          params = base_teams_update_params.merge({
            action_id: action,
            error: error_message
          })

          update_hook = described_class.new(params)

          captured_params = nil
          allow(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |params|
            captured_params = params
            instance_double(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_updated_params: {})
          end

          update_hook.send(:template_params)

          expect(captured_params[:error]).to eq(error_message)
          expect(captured_params[:action_id]).to eq(action)
        end
      end
    end
  end
end
