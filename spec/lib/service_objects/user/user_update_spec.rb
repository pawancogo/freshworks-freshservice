# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceObjects::User::UserUpdate, type: :unit do
  include RolesHelper
  include WorkspacesHelper
  include AccountHelper
  include UsersHelper

  describe 'after_commit_actions' do
    let(:user) { double('User', id: 1, deleted?: false, saved_change_to_helpdesk_agent: [false, true], helpdesk_agent?: true, previous_changes: {}, agent_or_pm_requester?: false, deactivated_agent?: false, notify_on_api_key_enablement: nil, decrease_in_process_add_request: nil, deactivating_user_transcation?: false, forgotten?: false, skip_reverse_sync: false, reactivating_user_transcation?: false) }
    let(:service) { described_class.allocate }

    before do
      allow(service).to receive(:user).and_return(user)
      allow(service).to receive(:params).and_return({})
      allow(service).to receive(:build_user_params).and_return({})
      allow(service).to receive(:instance_variable_get).with(:@params).and_return({})
      allow(service).to receive(:instance_variable_get).with(:@user).and_return(user)
      allow(service).to receive(:load_record).and_return(user)
      allow(service).to receive(:args).and_return({ user_obj: user, params: {} })
      allow(service).to receive(:initialize).and_return(true)
      allow(service).to receive(:perform_user_updates).and_return(true)
      allow(service).to receive(:handle_conditional_updates).and_return(true)
      allow(service).to receive(:super).and_return(true)
      allow(user).to receive(:collect_saved_changes)
      allow(user).to receive(:filter_req_gp_events)
      service.instance_variable_set(:@user, user)
      service.instance_variable_set(:@params, {})
    end

    it 'calls send_freddy_insights_metrics' do
      expect(service).to receive(:send_freddy_insights_metrics)
      service.send(:after_commit_actions)
    end
  end

  describe 'freddy insights metrics' do
    let(:user) { double('User', id: 1, deleted?: false, saved_change_to_helpdesk_agent: [false, true], helpdesk_agent?: true) }
    let(:logger) { double('Logger', info: nil, error: nil) }
    let(:service) { described_class.allocate }

    before do
      allow(Rails).to receive(:logger).and_return(logger)
      allow(NewRelic::Agent).to receive(:notice_error)
      allow(service).to receive(:user).and_return(user)
      allow(service).to receive(:params).and_return({})
      allow(service).to receive(:build_user_params).and_return({})
      allow(service).to receive(:instance_variable_get).with(:@params).and_return({})
      allow(service).to receive(:instance_variable_get).with(:@user).and_return(user)
      allow(service).to receive(:load_record).and_return(user)
      allow(service).to receive(:args).and_return({ user_obj: user, params: {} })
      allow(service).to receive(:initialize).and_return(true)
      service.instance_variable_set(:@user, user)
      service.instance_variable_set(:@params, {})
    end

    context 'when sending metrics' do
      describe '#send_freddy_insights_metrics' do
        it 'handles nil user' do
          allow(service).to receive(:user).and_return(nil)
          expect(SidekiqWorker).to receive(:enqueue).with(
            FreddyInsights::Handlers::UserStateChangeHandler,
            {
              user_id: nil,
              agent_change: nil,
              params: {}
            }
          )
          service.send(:send_freddy_insights_metrics)
        end

        it 'handles nil saved_change_to_helpdesk_agent' do
          allow(user).to receive(:saved_change_to_helpdesk_agent).and_return(nil)
          expect(SidekiqWorker).to receive(:enqueue).with(
            FreddyInsights::Handlers::UserStateChangeHandler,
            {
              user_id: user.id,
              agent_change: nil,
              params: {}
            }
          )
          service.send(:send_freddy_insights_metrics)
        end

        it 'enqueues UserStateChangeHandler with correct parameters' do
          expect(SidekiqWorker).to receive(:enqueue).with(
            FreddyInsights::Handlers::UserStateChangeHandler,
            {
              user_id: user.id,
              agent_change: [false, true],
              params: {}
            }
          )
          service.send(:send_freddy_insights_metrics)
        end

        it 'handles error in SidekiqWorker.enqueue' do
          error = StandardError.new('Test error')
          allow(SidekiqWorker).to receive(:enqueue).with(FreddyInsights::Handlers::UserStateChangeHandler, { user_id: user.id, agent_change: [false, true], params: {} }).and_raise(error)
          expect(logger).to receive(:error).with('Error enqueueing UserStateHandler: Test error')
          expect(NewRelic::Agent).to receive(:notice_error).with(error)
          service.send(:send_freddy_insights_metrics)
        end
      end
    end
  end
end
