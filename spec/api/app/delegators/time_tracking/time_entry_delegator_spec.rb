# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TimeTracking::TimeEntryDelegator, type: :model do
  include AccountHelper
  include UsersHelper
  include TicketHelper

  let(:agent) { @agent }
  let(:parent_ticket) { create_ticket(responder_id: agent.id, status: 2) }

  let(:base_params) do
    {
      agent_id: agent.id,
      time_spent: '01:30'
    }
  end

  let(:delegator_options) do
    {
      parent: parent_ticket,
      params: base_params,
      action: 'create'
    }
  end

  before do
    @account.make_current
    User.current = agent
    # Mock agents_details_from_cache for valid_agent? validation
    allow(Account.current).to receive(:agents_details_from_cache).and_return([agent])
  end

  describe '#initialize' do
    context 'agent_id assignment' do
      let!(:other_agent) { add_test_agent(@account) }

      before do
        allow(Account.current).to receive(:agents_details_from_cache).and_return([agent, other_agent])
      end

      context 'when agent_id is provided in params' do
        let(:params_with_agent) { base_params.merge(agent_id: other_agent.id) }
        let(:options_with_agent) { delegator_options.merge(params: params_with_agent) }

        it 'uses the provided agent_id for create action' do
          options = options_with_agent.merge(action: 'create')
          subject = described_class.new(options)
          expect(subject.agent_id).to eq(other_agent.id)
        end

        it 'uses the provided agent_id for update action' do
          options = options_with_agent.merge(action: 'update')
          subject = described_class.new(options)
          expect(subject.agent_id).to eq(other_agent.id)
        end

        it 'uses the provided agent_id for delete action' do
          options = options_with_agent.merge(action: 'delete')
          subject = described_class.new(options)
          expect(subject.agent_id).to eq(other_agent.id)
        end
      end

      context 'when agent_id is NOT provided in params' do
        let(:params_without_agent) { base_params.except(:agent_id) }
        let(:options_without_agent) { delegator_options.merge(params: params_without_agent) }

        it 'falls back to User.current.id for create action' do
          options = options_without_agent.merge(action: 'create')
          subject = described_class.new(options)
          expect(subject.agent_id).to eq(User.current.id)
        end

        it 'falls back to User.current.id for update action' do
          options = options_without_agent.merge(action: 'update')
          subject = described_class.new(options)
          expect(subject.agent_id).to eq(User.current.id)
        end

        it 'falls back to User.current.id for delete action' do
          options = options_without_agent.merge(action: 'delete')
          subject = described_class.new(options)
          expect(subject.agent_id).to eq(User.current.id)
        end
      end

      context 'when agent_id is nil in params' do
        let(:params_with_nil_agent) { base_params.merge(agent_id: nil) }
        let(:options_with_nil_agent) { delegator_options.merge(params: params_with_nil_agent) }

        it 'falls back to User.current.id' do
          subject = described_class.new(options_with_nil_agent)
          expect(subject.agent_id).to eq(User.current.id)
        end
      end
    end
  end

  describe 'validations' do
    context 'when all parameters are valid' do
      it 'is valid' do
        subject = described_class.new(delegator_options)
        expect(subject).to be_valid
      end
    end
  end

  describe '#validate_time_entry_creation' do
    context 'when advanced_time_tracking is enabled (MSP)', account_mode: :msp do
      before do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      end

      context 'when action is create' do
        let(:create_options) { delegator_options.merge(action: 'create') }

        context 'when time entry creation is allowed' do
          before do
            allow(::Config).to receive(:time_tracking_config).and_return({
              'ticket_time_entry_configs' => {
                auto_start_timer: true,
                disable_time_tracking_by_status_ids: [1, 3]
              }
            })
          end

          it 'is valid' do
            subject = described_class.new(create_options)
            expect(subject).to be_valid
          end

          it 'does not add errors' do
            subject = described_class.new(create_options)
            subject.valid?
            expect(subject.errors[:base]).to be_empty
          end
        end

        context 'when time entry creation is not allowed (status is disabled)' do
          let(:parent_with_disabled_status) do
            ticket = create_ticket(responder_id: agent.id)
            ticket.status = 1
            ticket
          end

          before do
            allow(::Config).to receive(:time_tracking_config).and_return({
              'ticket_time_entry_configs' => {
                auto_start_timer: true,
                disable_time_tracking_by_status_ids: [1, 3]
              }
            }).at_least(:once)
          end

          it 'is not valid when time_entry_creation_allowed? returns false' do
            options = create_options.merge(parent: parent_with_disabled_status)
            delegator = described_class.new(options)
            allow(delegator).to receive(:time_entry_creation_allowed?).and_return(false)
            expect(delegator).not_to be_valid
          end

          it 'adds error to base when time_entry_creation_allowed? returns false' do
            options = create_options.merge(parent: parent_with_disabled_status)
            delegator = described_class.new(options)
            allow(delegator).to receive(:time_entry_creation_allowed?).and_return(false)
            delegator.valid?
            expect(delegator.errors[:base]).to be_present
          end
        end

        context 'when time tracking configs are blank' do
          before do
            allow(::Config).to receive(:time_tracking_config).and_return({})
          end

          it 'is valid (creation allowed when no configs)' do
            subject = described_class.new(create_options)
            expect(subject).to be_valid
          end
        end
      end

      context 'when action is update' do
        let(:update_options) { delegator_options.merge(action: 'update') }
        let(:parent_with_disabled_status) { create_ticket(responder_id: agent.id, status: 1) }

        before do
          allow(::Config).to receive(:time_tracking_config).and_return({
            'ticket_time_entry_configs' => {
              disable_time_tracking_by_status_ids: [1, 3]
            }
          })
        end

        it 'does not run validation (not create action)' do
          options = update_options.merge(parent: parent_with_disabled_status)
          subject = described_class.new(options)
          expect(subject).to be_valid
        end
      end

      context 'when action is delete' do
        let(:delete_options) { delegator_options.merge(action: 'delete') }
        let(:parent_with_disabled_status) { create_ticket(responder_id: agent.id, status: 1) }
        let(:options_with_disabled_status) do
          delete_options.merge(parent: parent_with_disabled_status)
        end

        before do
          allow(::Config).to receive(:time_tracking_config).and_return({
            'ticket_time_entry_configs' => {
              disable_time_tracking_by_status_ids: [1, 3]
            }
          })
        end

        it 'does not run validation (not create action)' do
          subject = described_class.new(options_with_disabled_status)
          expect(subject).to be_valid
        end
      end
    end
  end

  describe '#current_object (private method)' do
    context 'when parent is set' do
      it 'returns the parent object' do
        subject = described_class.new(delegator_options)
        expect(subject.send(:current_object)).to eq(parent_ticket)
      end
    end

    context 'when parent is different object' do
      let(:another_ticket) { create_ticket(responder_id: agent.id) }
      let(:options_with_different_parent) do
        delegator_options.merge(parent: another_ticket)
      end

      it 'returns the correct parent' do
        subject = described_class.new(options_with_different_parent)
        expect(subject.send(:current_object)).to eq(another_ticket)
      end

      it 'does not return the wrong parent' do
        subject = described_class.new(options_with_different_parent)
        expect(subject.send(:current_object)).not_to eq(parent_ticket)
      end
    end

    context 'when parent is nil' do
      let(:options_with_nil_parent) do
        delegator_options.merge(parent: nil)
      end

      it 'returns nil' do
        subject = described_class.new(options_with_nil_parent)
        expect(subject.send(:current_object)).to be_nil
      end
    end
  end

  describe 'integration with AutoStartUtil', account_mode: :msp do
    context 'when checking time_entry_creation_allowed?' do
      before do
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
        allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
      end

      context 'with nil module_configs' do
        before do
          allow(::Config).to receive(:time_tracking_config).and_return({
            'other_module_configs' => {}
          })
        end

        it 'allows creation when module configs are not found' do
          subject = described_class.new(delegator_options)
          expect(subject).to be_valid
        end
      end

      context 'with disable_time_tracking_by_status_ids as nil' do
        before do
          allow(::Config).to receive(:time_tracking_config).and_return({
            'ticket_time_entry_configs' => {
              disable_time_tracking_by_status_ids: nil
            }
          })
        end

        it 'allows creation when status list is nil' do
          subject = described_class.new(delegator_options)
          expect(subject).to be_valid
        end
      end

      context 'with multiple disabled statuses' do
        let(:parent_with_status2) { create_ticket(responder_id: agent.id, status: 2) }
        let(:parent_with_status5) { create_ticket(responder_id: agent.id, status: 5) }

        before do
          allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
          allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
          allow(::Config).to receive(:time_tracking_config).and_return({
            'ticket_time_entry_configs' => {
              disable_time_tracking_by_status_ids: [1, 3, 5, 7]
            }
          })
        end

        it 'allows creation when status is not in disabled list' do
          options = delegator_options.merge(parent: parent_with_status2)
          subject = described_class.new(options)
          expect(subject).to be_valid
        end

        it 'blocks creation when status is in disabled list' do
          options = delegator_options.merge(parent: parent_with_status5)
          subject = described_class.new(options)
          expect(subject).not_to be_valid
          expect(subject.errors[:base]).to be_present
        end
      end
    end
  end
end
