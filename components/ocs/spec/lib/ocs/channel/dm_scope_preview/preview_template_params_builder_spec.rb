# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/channel_helper'

RSpec.describe Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, type: :serviceobject do
  include TicketHelper
  include Ocs::ChannelHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'TestTemplateParamsBuilder error handling integration' do
    let(:dummy_ticket_display_id) { 54321 }
    let(:test_user) { add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id }) }

    let(:base_test_params) do
      {
        ticket_display_id: dummy_ticket_display_id,
        action_id: 'acknowledge',
        performer_id: @agent.id,
        performer_name: @agent.name,
        channel_type: 'test',
        template: 'ticket_updated_notification'
      }
    end

    describe '#ticket_updated_params' do
      context 'when params[:error] is not present' do
        it 'should not include error key in ticket updated params' do
          builder = described_class.new(base_test_params)
          mock_template = {
            ticket_display_id: dummy_ticket_display_id,
            action_id: 'acknowledge',
            performer_name: @agent.name
          }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:callback_meta).and_return(nil)
          result = builder.ticket_updated_params
          expect(result).not_to have_key(:error)
          expect(result[:action_id]).to eq('acknowledge')
          expect(result[:performer_name]).to eq(@agent.name)
        end

        it 'should build ticket updated params without error field when error is absent' do
          builder = described_class.new(base_test_params)
          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return('acknowledge')
          allow(builder).to receive(:callback_meta).and_return({ notification_log_id: SecureRandom.hex })
          result = builder.ticket_updated_params
          expect(result[:action_id]).to eq('acknowledge')
          expect(result[:performer_name]).to eq(@agent.name)
          expect(result).not_to have_key(:error)
        end
      end

      context 'when params[:error] is present' do
        let(:error_message) { 'Test notification error occurred' }
        let(:params_with_error) do
          base_test_params.merge({
            error: error_message
          })
        end

        it 'should include error key in ticket updated params when error is present' do
          builder = described_class.new(params_with_error)
          mock_template = {
            ticket_display_id: dummy_ticket_display_id,
            action_id: 'acknowledge',
            performer_name: @agent.name
          }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:callback_meta).and_return(nil)
          result = builder.ticket_updated_params
          expect(result).to have_key(:error)
          expect(result[:error]).to eq(error_message)
          expect(result[:action_id]).to eq('acknowledge')
          expect(result[:performer_name]).to eq(@agent.name)
        end

        it 'should preserve error message exactly as provided in params' do
          custom_error = 'Custom test template error message'
          custom_params = base_test_params.merge({ error: custom_error })
          builder = described_class.new(custom_params)
          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return('escalate')
          allow(builder).to receive(:callback_meta).and_return(nil)
          result = builder.ticket_updated_params
          expect(result[:error]).to eq(custom_error)
          expect(result[:action_id]).to eq('escalate')
        end

        it 'should handle complex error objects in template params' do
          complex_error = {
            message: 'Template validation failed',
            code: 500,
            details: ['Invalid channel type', 'Missing required fields']
          }
          complex_params = base_test_params.merge({ error: complex_error })
          builder = described_class.new(complex_params)
          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return('resolve')
          allow(builder).to receive(:callback_meta).and_return(nil)
          result = builder.ticket_updated_params
          expect(result[:error]).to eq(complex_error)
          expect(result[:action_id]).to eq('resolve')
        end
      end

      context 'when params[:error] is falsy' do
        it 'should not include error key when error is nil' do
          params_with_nil_error = base_test_params.merge({ error: nil })
          builder = described_class.new(params_with_nil_error)
          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return('acknowledge')
          allow(builder).to receive(:callback_meta).and_return(nil)
          result = builder.ticket_updated_params
          expect(result).not_to have_key(:error)
        end

        it 'should include error key when error is empty string' do
          params_with_empty_error = base_test_params.merge({ error: '' })
          builder = described_class.new(params_with_empty_error)
          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return('acknowledge')
          allow(builder).to receive(:callback_meta).and_return(nil)
          result = builder.ticket_updated_params
          # Line 29: Since params[:error] is '' (truthy in Ruby), condition is true, error should be included
          expect(result).to have_key(:error)
          expect(result[:error]).to eq('')
        end

        it 'should not include error key when error is false' do
          params_with_false_error = base_test_params.merge({ error: false })
          builder = described_class.new(params_with_false_error)
          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return('acknowledge')
          allow(builder).to receive(:callback_meta).and_return(nil)
          result = builder.ticket_updated_params
          expect(result).not_to have_key(:error)
        end
      end
    end

    describe 'integration with other conditional fields' do
      context 'when both error and action_response_code are present' do
        it 'should include both fields when both conditions are met' do
          params_with_both = base_test_params.merge({
            error: 'Test error message',
            action_response_code: 'ERROR_123'
          })
          params_with_both[:callback_meta] = { notification_log_id: SecureRandom.hex }
          builder = described_class.new(params_with_both)
          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return('acknowledge')
          result = builder.ticket_updated_params
          expect(result[:error]).to eq('Test error message')
          expect(result[:action_response_code]).to eq('ERROR_123')
          expect(result).to have_key(:callback_meta)
        end
      end

      context 'when only action_response_code is present but error is not' do
        it 'should include action_response_code but not error' do
          params_with_response_code = base_test_params.merge({
            action_response_code: 'SUCCESS_200'
          })
          builder = described_class.new(params_with_response_code)

          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return('resolve')
          allow(builder).to receive(:callback_meta).and_return(nil)

          result = builder.ticket_updated_params

          expect(result[:action_response_code]).to eq('SUCCESS_200')
          expect(result).not_to have_key(:error)
          expect(result[:action_id]).to eq('resolve')
        end
      end
    end

    describe 'error handling in different test scenarios' do
      it 'should handle error with numeric values' do
        numeric_error = 404
        params_with_numeric_error = base_test_params.merge({ error: numeric_error })
        builder = described_class.new(params_with_numeric_error)

        mock_template = { ticket_display_id: dummy_ticket_display_id }
        allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
        allow(builder).to receive(:transformed_action_id).and_return('acknowledge')
        allow(builder).to receive(:callback_meta).and_return(nil)
        result = builder.ticket_updated_params
        expect(result[:error]).to eq(numeric_error)
      end

      it 'should work correctly with different action types and error combinations' do
        %w[acknowledge resolve escalate].each do |action|
          error_message = "#{action} operation failed"
          params = base_test_params.merge({
            action_id: action,
            error: error_message
          })
          builder = described_class.new(params)
          mock_template = { ticket_display_id: dummy_ticket_display_id }
          allow(builder).to receive(:get_ticket_created_test_template).and_return(mock_template.dup)
          allow(builder).to receive(:transformed_action_id).and_return(action)
          allow(builder).to receive(:callback_meta).and_return(nil)
          result = builder.ticket_updated_params
          expect(result[:error]).to eq(error_message)
          expect(result[:action_id]).to eq(action)
        end
      end
    end
  end
end
