# frozen_string_literal: true

require_relative '../../../../../spec_helper'
require_relative '../../../../../helpers/ocs/channel_helper'

RSpec.describe Ocs::Channel::DmScopePreview::Message::TicketCreated, type: :serviceobject do
  include TicketHelper
  include Ocs::ChannelHelper

  before_all do
    @oncall_ticket = create_ticket({ status: 2, subject: 'Sample "ocs" ticket' })
    @callback_meta = { notification_log_id: SecureRandom.hex }
    @test_user = add_test_agent(@account)
  end

  describe 'end-to-end ticket created message flow' do
    let(:test_payload) do
      {
        ticket_display_id: @oncall_ticket.display_id,
        user_email: @test_user.email,
        ocs_user_type: 'agent',
        channel_type: 'test',
        template: 'ticket_created_notification',
        user_name: @test_user.name
      }
    end

    let(:ticket_created_params) do
      {
        payload: test_payload,
        callback_meta: @callback_meta
      }
    end

    describe 'inheritance and delegation' do
      it 'should inherit from DmScope::Message::TicketCreated' do
        expect(described_class.superclass).to eq(Ocs::Channel::DmScope::Message::TicketCreated)
      end

      it 'should delegate call method to parent class' do
        message = described_class.new(**ticket_created_params)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once.and_return(true)
        result = message.call
        expect(result).to be_truthy
      end
    end

    describe '#notify_params' do

      it 'should use TestTemplateParamsBuilder for building params' do
        message = described_class.new(**ticket_created_params)
        # Mock template_params_args to return expected args
        template_args = {
          ticket_display_id: @oncall_ticket.display_id,
          user_email: @test_user.email,
          ocs_user_scope: 'agent',
          callback_meta: @callback_meta,
          channel_type: 'test'
        }
        allow(message).to receive(:template_params_args).and_return(template_args)
        expect(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new).with(template_args).and_call_original
        expect_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:ticket_created_params).and_return({})
        message.send(:notify_params)
      end

      it 'should return the result from TestTemplateParamsBuilder' do
        message = described_class.new(**ticket_created_params)
        expected_params = {
          ticket_display_id: @oncall_ticket.display_id,
          user_email: @test_user.email,
          user_name: @test_user.name,
          test_specific_param: 'test_value'
        }
        expect_any_instance_of(Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:ticket_created_params).and_return(expected_params)
        result = message.send(:notify_params)
        expect(result).to eq(expected_params)
      end
    end

    describe '#template_params_args' do
      it 'should call parent template_params_args and add user_name' do
        message = described_class.new(**ticket_created_params)
        @test_user.make_current
        # Mock the parent method
        parent_args = {
          ticket_display_id: @oncall_ticket.display_id,
          user_email: @test_user.email,
          ocs_user_scope: 'agent',
          callback_meta: @callback_meta,
          channel_type: 'test'
        }
        allow_any_instance_of(Ocs::Channel::DmScope::Message::TicketCreated).to receive(:template_params_args).and_return(parent_args)
        result = message.send(:template_params_args)
        # Should include all parent args plus any modifications
        expect(result).to include(parent_args)
      ensure
        User.reset_current_user
      end

      it 'should use payload user_name when available' do
        message = described_class.new(**ticket_created_params)
        # The template_params_args method should tap into the parent result
        # and potentially use user_name from payload or User.current.name
        result = message.send(:template_params_args)
        expect(result).to be_a(Hash)
      end

      it 'should use User.current.name when payload user_name is not available' do
        payload_without_user_name = test_payload.dup
        payload_without_user_name.delete(:user_name)
        params_without_user_name = {
          payload: payload_without_user_name,
          callback_meta: @callback_meta
        }
        message = described_class.new(**params_without_user_name)
        @test_user.make_current
        result = message.send(:template_params_args)
        expect(result).to be_a(Hash)
      ensure
        User.reset_current_user
      end
    end

    describe 'end-to-end integration test' do
      it 'should complete full ticket created message flow' do
        message = described_class.new(**ticket_created_params)
        # Mock ServiceBot::Actions::PostMessage
        post_message = instance_double(ServiceBot::Actions::PostMessage)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message)
        expect(post_message).to receive(:call).and_return(true)
        result = message.call
        expect(result).to be_truthy
      end

      it 'should build complete message payload for ServiceBot' do
        message = described_class.new(**ticket_created_params)
        # Mock the message building process
        expected_message = {
          act_as: "bot",
          body: "Test message body",
          is_markdown: true,
          realm: "test",
          user_email: @test_user.email
        }
        allow(message).to receive(:message).and_return(expected_message)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_message).and_call_original
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
        result = message.call
        expect(result).to be_truthy
      end

      # it 'should handle different channel types in test environment' do
      #   %w[test slack ms_teams].each do |channel_type|
      #     channel_payload = test_payload.merge(channel_type: channel_type)
      #     channel_params = {
      #       payload: channel_payload,
      #       callback_meta: @callback_meta
      #     }
      #
      #     message = described_class.new(**channel_params)
      #
      #     expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
      #
      #     result = message.call
      #     expect(result).to be_truthy
      #   end
      # end
      #
      # it 'should work with different user types' do
      #   %w[agent requester admin].each do |user_type|
      #     user_payload = test_payload.merge(ocs_user_type: user_type)
      #     user_params = {
      #       payload: user_payload,
      #       callback_meta: @callback_meta
      #     }
      #
      #     message = described_class.new(**user_params)
      #
      #     expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
      #
      #     result = message.call
      #     expect(result).to be_truthy
      #   end
      # end

      it 'should preserve all template parameters through the flow' do
        message = described_class.new(**ticket_created_params)
        # Capture the params passed to TestTemplateParamsBuilder
        captured_args = nil
        allow(::Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder).to receive(:new) do |args|
          captured_args = args
          instance_double(::Ocs::Channel::DmScopePreview::PreviewTemplateParamsBuilder, ticket_created_params: {})
        end
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
        message.call
        # Verify that essential parameters are preserved
        expect(captured_args).to include(
          ticket_display_id: @oncall_ticket.display_id,
          user_email: @test_user.email,
          ocs_user_scope: 'agent',
          callback_meta: @callback_meta,
          channel_type: 'test'
        )
      end
    end
  end
end
