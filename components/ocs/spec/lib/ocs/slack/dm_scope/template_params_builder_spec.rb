# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/slack_helper'

RSpec.describe Ocs::Slack::DmScope::TemplateParamsBuilder, type: :serviceobject do
  include TicketHelper
  include Ocs::SlackHelper
  include GroupHelper

  let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
  let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
  let(:input_slack) do {
    channel_type: :slack,
    ticket_display_id: ocs_ticket.display_id,
    user_email: @agent.make_current.email,
    ocs_user_scope: :agent,
    callback_meta: { notification_log_id: SecureRandom.hex }
  }
  end

  before do
    @account.features.oncall_scheduling.create
    expect_any_instance_of(Account).to receive(:installed_app_data).at_least(:once).and_return(service_bot_stub)
  end

  describe 'ticket_created_params_slack' do
    let(:obj) { described_class.new(input_slack) }
    let(:output) { obj.ticket_created_params }

    it 'should construct ticket params successfully for ticket created event' do
      expect(output.keys).to match_array(ticket_created_keys)
    end

    context 'when ocs_ticket is not acknowledged and not resolved' do
      it 'should construct all 3 ocs action buttons(acknowledge, resolve, escalate)' do
        expect(output.dig(:ocs_agent_actions, :buttons)).to match_array([:acknowledge, :resolve, :escalate])
      end
    end

    context 'when ocs_ticket is acknowledged but not resolved' do
      it 'should construct all 3 ocs action buttons(resolve, escalate)' do
        ocs_ticket.acknowledged_by = @agent
        ocs_ticket.save
        expect(output.dig(:ocs_agent_actions, :buttons)).to match_array([:acknowledge, :resolve, :escalate])
      end
    end

    context 'when ocs_ticket is acknowledged and resolved' do
      it 'should not construct any ocs action buttons' do
        ocs_ticket.acknowledged_by = @agent
        ocs_ticket.save
        ocs_ticket.skip_closure_rules = true
        ocs_ticket.update(status: ::Ticket::ApiTicketConstants::RESOLVED)
        expect(output.dig(:ocs_agent_actions, :buttons)).to match_array([])
      end
    end

    context 'when ocs_user_scope is stakeholder' do
      it 'should not construct any ocs action buttons' do
        input_slack[:ocs_user_scope] = 'stakeholder'
        expect(output[:ocs_agent_actions]).to eq(nil)
      end
    end

    context 'when ocs_user_scope is agent' do
      it 'should construct all 3 ocs action buttons(acknowledge, resolve, escalate)' do
        expect(output.dig(:ocs_agent_actions, :buttons)).to match_array([:acknowledge, :resolve, :escalate])
      end
    end
  end

  describe 'ticket_updated_params_slack' do
    let(:obj) { described_class.new(input_slack) }
    let(:output) { obj.ticket_updated_params }

    it 'should construct ticket params successfully for ticket updated event' do
      expect(output.keys).to match_array(ticket_updated_keys_notify_params)
    end

    shared_examples 'ocs_agent_actions_on_ticket_update' do |action_id|
      context "when #{action_id} button is clicked" do
        it 'should not give return any ocs_agent_actions' do
          input_slack[:action_id] = action_id
          expect(output[:ocs_agent_actions]).to be(nil)
        end
      end
    end

    include_examples 'ocs_agent_actions_on_ticket_update', :acknowledge
    include_examples 'ocs_agent_actions_on_ticket_update', :resolve
    include_examples 'ocs_agent_actions_on_ticket_update', :escalate
  end

  # Test coverage for base TemplateParamsBuilder class methods (lines 19, 24, 34, 77, 82)
  describe 'base class agent notification handling' do
    let(:performer_name) { 'Test Performer Agent' }

    describe '#ticket_created_params with agent notification type' do
      context 'when notification_type is agent' do
        let(:agent_params) do
          input_slack.merge(
            notification_type: 'agent',
            performer_name: performer_name
          )
        end

        let(:builder) { described_class.new(agent_params) }

        it 'should call add_agent_params when notification_type is agent' do
          # Line 19: add_agent_params(hsh) if params[:notification_type].eql?('agent')
          expect(builder).to receive(:add_agent_params).with(kind_of(Hash)).and_call_original
          result = builder.ticket_created_params

          # Line 24: hsh[:performer_name] = params[:performer_name] (inside add_agent_params)
          expect(result[:performer_name]).to eq(performer_name)
          expect(result[:notification_type]).to eq('agent')
        end

        it 'should include performer_name in the result when notification_type is agent' do
          result = builder.ticket_created_params
          # This tests that line 24 is executed: hsh[:performer_name] = params[:performer_name]
          expect(result[:performer_name]).to eq(performer_name)
        end
      end

      context 'when notification_type is not agent' do
        let(:group_params) do
          input_slack.merge(
            notification_type: 'group',
            performer_name: performer_name
          )
        end

        let(:builder) { described_class.new(group_params) }

        it 'should not call add_agent_params when notification_type is not agent' do
          # Line 19: Testing the negative case
          expect(builder).not_to receive(:add_agent_params)
          result = builder.ticket_created_params

          expect(result[:notification_type]).to eq('group')
          expect(result[:performer_name]).to be_nil
        end
      end

      context 'when ocs_user_scope is stakeholder' do
        let(:stakeholder_params) do
          input_slack.merge(
            notification_type: 'agent',
            performer_name: performer_name,
            ocs_user_scope: 'stakeholder'
          )
        end

        let(:builder) { described_class.new(stakeholder_params) }

        it 'should return early and not call add_agent_params for stakeholders' do
          # When stakeholder? returns true, should return early and not execute line 19
          expect(builder).not_to receive(:add_agent_params)
          result = builder.ticket_created_params

          # Should not have agent-specific fields
          expect(result[:performer_name]).to be_nil
          expect(result[:ocs_agent_actions]).to be_nil
          expect(result[:callback_meta]).to be_nil
          expect(result[:notification_type]).to be_nil
        end
      end
    end

    describe '#ticket_updated_params with agent notification type' do
      context 'when notification_type is agent' do
        let(:agent_params) do
          input_slack.merge(
            notification_type: 'agent',
            performer_name: performer_name,
            action_id: 'acknowledge'
          )
        end

        let(:builder) { described_class.new(agent_params) }

        it 'should call add_agent_params when notification_type is agent' do
          # Line 34: add_agent_params(hsh) if params[:notification_type].eql?('agent')
          expect(builder).to receive(:add_agent_params).with(kind_of(Hash)).and_call_original
          result = builder.ticket_updated_params

          # Line 24: hsh[:performer_name] = params[:performer_name] (inside add_agent_params)
          expect(result[:performer_name]).to eq(performer_name)
          expect(result[:notification_type]).to eq('agent')
        end
      end

      context 'when notification_type is not agent' do
        let(:group_params) do
          input_slack.merge(
            notification_type: 'group',
            performer_name: performer_name,
            action_id: 'resolve'
          )
        end

        let(:builder) { described_class.new(group_params) }

        it 'should not call add_agent_params when notification_type is not agent' do
          # Line 34: Testing the negative case
          expect(builder).not_to receive(:add_agent_params)
          result = builder.ticket_updated_params

          expect(result[:notification_type]).to eq('group')
          # performer_name should still be set from line 30, but not from add_agent_params
          expect(result[:performer_name]).to eq(performer_name)
        end
      end
    end

    describe '#button_list agent handling' do
      context 'when notification_type is agent' do
        let(:agent_params) do
          input_slack.merge(notification_type: 'agent')
        end

        let(:builder) { described_class.new(agent_params) }

        it 'should return agent_button_list when notification_type is agent' do
          # Line 77: return agent_button_list if params[:notification_type].eql?('agent')
          expect(builder).to receive(:agent_button_list).and_call_original
          result = builder.send(:button_list)

          # Line 82: [:acknowledge, :resolve] (return value of agent_button_list)
          expect(result).to eq([:acknowledge, :resolve])
        end
      end

      context 'when notification_type is not agent' do
        let(:group_params) do
          input_slack.merge(notification_type: 'group')
        end

        let(:builder) { described_class.new(group_params) }

        it 'should return default buttons when notification_type is not agent' do
          # Line 77: Testing the negative case
          expect(builder).not_to receive(:agent_button_list)
          result = builder.send(:button_list)

          expect(result).to eq([:acknowledge, :resolve, :escalate])
        end
      end

      context 'when ticket is not active (resolve_case?)' do
        let(:agent_params) do
          input_slack.merge(notification_type: 'agent')
        end

        let(:builder) { described_class.new(agent_params) }

        it 'should return empty array when resolve_case? is true, regardless of notification_type' do
          # Mock resolve_case? to return true
          allow(builder).to receive(:resolve_case?).and_return(true)

          result = builder.send(:button_list)

          # Should return early with empty array, not executing line 77
          expect(result).to eq([])
        end
      end
    end

    describe '#agent_button_list' do
      let(:builder) { described_class.new(input_slack) }

      it 'should return acknowledge and resolve buttons' do
        # Line 82: [:acknowledge, :resolve]
        result = builder.send(:agent_button_list)
        expect(result).to eq([:acknowledge, :resolve])
      end
    end

    describe '#add_agent_params' do
      let(:agent_params) do
        input_slack.merge(performer_name: performer_name)
      end
      let(:builder) { described_class.new(agent_params) }
      let(:test_hash) { {} }

      it 'should add performer_name to the hash' do
        # Line 24: hsh[:performer_name] = params[:performer_name]
        builder.send(:add_agent_params, test_hash)
        expect(test_hash[:performer_name]).to eq(performer_name)
      end

      it 'should not modify other keys in the hash' do
        test_hash[:existing_key] = 'existing_value'
        builder.send(:add_agent_params, test_hash)

        expect(test_hash[:existing_key]).to eq('existing_value')
        expect(test_hash[:performer_name]).to eq(performer_name)
      end
    end

    # Integration tests to ensure all lines work together
    describe 'integration tests for agent notification flow' do
      let(:agent_params) do
        input_slack.merge(
          notification_type: 'agent',
          performer_name: performer_name
        )
      end

      let(:builder) { described_class.new(agent_params) }

      it 'should execute all agent-specific code paths in ticket_created_params' do
        result = builder.ticket_created_params

        # Verify all the lines we're testing are working together
        expect(result[:notification_type]).to eq('agent')  # Line 18
        expect(result[:performer_name]).to eq(performer_name)  # Lines 19 + 24
        expect(result[:ocs_agent_actions][:buttons]).to eq([:acknowledge, :resolve])  # Lines 77 + 82
      end

      it 'should execute all agent-specific code paths in ticket_updated_params' do
        agent_params[:action_id] = 'acknowledge'
        builder = described_class.new(agent_params)
        result = builder.ticket_updated_params

        # Verify all the lines we're testing are working together
        expect(result[:notification_type]).to eq('agent')  # Line 32
        expect(result[:performer_name]).to eq(performer_name)  # Lines 34 + 24
      end
    end
  end
end
