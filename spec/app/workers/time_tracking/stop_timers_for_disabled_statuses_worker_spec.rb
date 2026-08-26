# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TimeTracking::StopTimersForDisabledStatusesWorker, type: :worker do
  include FactoryBot::Syntax::Methods
  include UsersHelper
  include Itil::ChangeHelper

  let(:user) { @agent || @account.users.first }
  let(:workspace) { Workspace.primary_workspace || @account.workspaces.first }
  let(:requester) { add_new_user(@account) }

  before do
    @account.make_current
    user&.make_current
    workspace&.make_current
    allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).and_call_original
    allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('advanced_time_tracking').and_return(true)
  end

  describe '#perform' do
    context 'when args have string keys' do
      let!(:ticket) { create(:ticket, account: @account, workspace_id: workspace.display_id, status: 3, requester_id: requester.id) }
      let(:args) do
        {
          'module_name' => 'ticket',
          'status_ids' => [3],
          'account_id' => @account.id,
          'user_id' => user.id
        }
      end

      it 'handles string keys in args by converting them to symbols' do
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call).and_return({})
        expect { described_class.new.perform(args) }.not_to raise_error
      end
    end

    context 'when set_current_user is called' do
      let!(:ticket) { create(:ticket, account: @account, workspace_id: workspace.display_id, status: 3, requester_id: requester.id) }
      let(:args) do
        {
          module_name: 'ticket',
          status_ids: [3],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'calls set_current_user with symbolized args' do
        worker = described_class.new
        expect(worker).to receive(:set_current_user).with(hash_including(user_id: user.id))
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call).and_return({})
        worker.perform(args)
      end
    end

    context 'when an error occurs during perform' do
      let(:args) do
        {
          module_name: 'ticket',
          status_ids: [3],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'logs error and reports to NewRelic without raising' do
        allow_any_instance_of(described_class).to receive(:stop_timers_for_items).and_raise(StandardError.new('Test error'))
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
        expect { described_class.new.perform(args) }.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(/StopTimersForDisabledStatusesWorker failed/)
        expect(NewRelic::Agent).to have_received(:notice_error)
      end
    end

    context 'when module is ticket' do
      let!(:ticket1) { create(:ticket, account: @account, workspace_id: workspace.display_id, status: 3, requester_id: requester.id) }
      let!(:ticket2) { create(:ticket, account: @account, workspace_id: workspace.display_id, status: 3, requester_id: requester.id) }
      let!(:ticket3) { create(:ticket, account: @account, workspace_id: workspace.display_id, status: 2, requester_id: requester.id) }

      let(:args) do
        {
          module_name: 'ticket',
          status_ids: [3],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'calls the TT service bulk stop timers API with correct params' do
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call) do |_, path, method, body|
          expect(path).to include('time-entries/bulk-update')
          expect(method).to eq('put')
          expect(body[:action]).to eq('stop_timers')
          expect(body[:payload][:parent_workable_ids]).to match_array([ticket1.display_id, ticket2.display_id])
          expect(body[:payload][:parent_workable_type]).to eq('Helpdesk::Ticket')
          {}
        end

        described_class.new.perform(args)
      end

      it 'does not include tickets with different status' do
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call) do |_, _path, _method, body|
          expect(body[:payload][:parent_workable_ids]).not_to include(ticket3.display_id)
          {}
        end

        described_class.new.perform(args)
      end
    end

    context 'when module is problem' do
      let!(:problem1) { create(:itil_problem, account: @account, workspace_id: workspace.display_id, status: 4, requester_id: requester.id) }
      let!(:problem2) { create(:itil_problem, account: @account, workspace_id: workspace.display_id, status: 4, requester_id: requester.id) }

      let(:args) do
        {
          module_name: 'problem',
          status_ids: [4],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'calls the TT service bulk stop timers API for problems' do
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call) do |_, _path, _method, body|
          expect(body[:payload][:parent_workable_ids]).to match_array([problem1.display_id, problem2.display_id])
          expect(body[:payload][:parent_workable_type]).to eq('Itil::Problem')
          {}
        end

        described_class.new.perform(args)
      end
    end

    context 'when module is change' do
      let!(:change1) { create_change(status: 5, requester_id: requester.id, workspace_id: workspace.display_id) }

      let(:args) do
        {
          module_name: 'change',
          status_ids: [5],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'calls the TT service bulk stop timers API for changes' do
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call) do |_, _path, _method, body|
          expect(body[:payload][:parent_workable_ids]).to include(change1.display_id)
          expect(body[:payload][:parent_workable_type]).to eq('Itil::Changes')
          {}
        end

        described_class.new.perform(args)
      end
    end

    context 'when module is release' do
      let!(:release1) { create(:itil_release, account: @account, workspace_id: workspace.display_id, status: 6, requester_id: requester.id) }

      let(:args) do
        {
          module_name: 'release',
          status_ids: [6],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'calls the TT service bulk stop timers API for releases' do
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call) do |_, _path, _method, body|
          expect(body[:payload][:parent_workable_ids]).to include(release1.display_id)
          expect(body[:payload][:parent_workable_type]).to eq('Itil::Release')
          {}
        end

        described_class.new.perform(args)
      end
    end

    context 'when no items match the status' do
      let(:args) do
        {
          module_name: 'ticket',
          status_ids: [999],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'does not call the TT service API when no items match the status' do
        expect_any_instance_of(TimeTracking::Actions::Base).not_to receive(:make_tt_rest_call)
        described_class.new.perform(args)
      end
    end

    context 'when invalid module name is provided' do
      let(:args) do
        {
          module_name: 'invalid_module',
          status_ids: [3],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'returns nil when module name is invalid and does not process any items' do
        expect_any_instance_of(TimeTracking::Actions::Base).not_to receive(:make_tt_rest_call)
        expect(Rails.logger).not_to receive(:info)
        described_class.new.perform(args)
      end
    end

    context 'when get_model_class raises NameError' do
      before do
        allow(Itil::TimeSheet::MODULE_HASH).to receive(:[]).and_return('NonExistent::Class::Name')
      end

      let(:args) do
        {
          module_name: 'ticket',
          status_ids: [3],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'logs error and returns nil without processing' do
        expect(Rails.logger).to receive(:error).with(/Failed to constantize class for module ticket/)
        expect_any_instance_of(TimeTracking::Actions::Base).not_to receive(:make_tt_rest_call)
        described_class.new.perform(args)
      end
    end

    context 'when processing items in batches' do
      let!(:tickets) { create_list(:ticket, 600, account: @account, workspace_id: workspace.display_id, status: 3, requester_id: requester.id) }

      let(:args) do
        {
          module_name: 'ticket',
          status_ids: [3],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'processes items in batches and calls stop_timers_for_parent_workables for each batch' do
        call_count = 0
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call) do |_, _path, _method, body|
          call_count += 1
          expect(body[:payload][:parent_workable_ids].size).to be <= 500
          {}
        end
        described_class.new.perform(args)
        expect(call_count).to eq(2)
      end

      it 'logs total count when items are processed' do
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call).and_return({})
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Stopped timers for 600 Helpdesk::Ticket items/)
        described_class.new.perform(args)
      end
    end

    context 'when no items are found' do
      let(:args) do
        {
          module_name: 'ticket',
          status_ids: [999],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'does not log info when total_count is 0' do
        expect(Rails.logger).not_to receive(:info).with(/Stopped timers/)
        described_class.new.perform(args)
      end
    end

    context 'when testing stop_timers_for_parent_workables method' do
      let!(:ticket) { create(:ticket, account: @account, workspace_id: workspace.display_id, status: 3, requester_id: requester.id) }
      let(:args) do
        {
          module_name: 'ticket',
          status_ids: [3],
          account_id: @account.id,
          user_id: user.id
        }
      end

      it 'calls stop_timers_for_parent_workables with correct request path and body' do
        allow_any_instance_of(TimeTracking::Actions::Base).to receive(:make_tt_rest_call) do |_, path, method, body|
          expect(path).to include('/api/_/time-tracking/channel/time-entries/bulk-update')
          expect(method).to eq('put')
          expect(body[:action]).to eq('stop_timers')
          expect(body[:payload][:parent_workable_ids]).to eq([ticket.display_id])
          expect(body[:payload][:parent_workable_type]).to eq('Helpdesk::Ticket')
          expect(body[:payload]).not_to have_key(:parent_workable_ws_id)
          {}
        end
        described_class.new.perform(args)
      end

      it 'constructs the correct request path, method, and body when stopping timers for parent workables' do
        worker = described_class.new
        parent_workable_ids = [ticket.display_id]
        parent_workable_type = 'Helpdesk::Ticket'
        {
          action: 'stop_timers',
          payload: {
            parent_workable_ids: parent_workable_ids,
            parent_workable_type: parent_workable_type
          }
        }
        expect(worker).to receive(:make_tt_rest_call) do |path, method, body|
          expect(path).to eq('/api/_/time-tracking/channel/time-entries/bulk-update')
          expect(method).to eq('put')
          expect(body[:action]).to eq('stop_timers')
          expect(body[:payload][:parent_workable_ids]).to eq(parent_workable_ids)
          expect(body[:payload][:parent_workable_type]).to eq(parent_workable_type)

          {}
        end
        worker.stop_timers_for_parent_workables(parent_workable_ids, parent_workable_type)
      end
    end

    context 'when config callback error handling (line 241)' do
      let(:old_config) do
        {
          time_sheet_configs: { start_day_of_week: 0 },
          ticket_time_entry_configs: {
            auto_start_timer: false,
            disable_time_tracking_by_status_ids: [4]
          }
        }
      end

      let(:new_config) do
        {
          time_sheet_configs: { start_day_of_week: 0 },
          ticket_time_entry_configs: {
            auto_start_timer: false,
            disable_time_tracking_by_status_ids: [4, 5]
          }
        }
      end

      it 'logs error and continues without raising when enqueue_stop_timers_for_disabled_statuses fails' do
        config = create(:config, config_type: Config::TYPES[:time_tracking], config: old_config, account_id: @account.id)
        allow_any_instance_of(::UtilityConcerns::CentralService).to receive(:push_to_central_v2)
        allow(config).to receive(:parse_config_changes).and_raise(StandardError.new('Test error for line 241'))
        expect(Rails.logger).to receive(:error).with(/Failed to enqueue timer stop for disabled statuses: Test error for line 241/)
        expect { config.update!(config: new_config) }.not_to raise_error
      end
    end

    context 'when config callback guard clause (line 233)' do
      let(:old_config) do
        {
          time_sheet_configs: { start_day_of_week: 0 },
          ticket_time_entry_configs: {
            auto_start_timer: false,
            disable_time_tracking_by_status_ids: [4]
          }
        }
      end

      let(:new_config) do
        {
          time_sheet_configs: { start_day_of_week: 0 },
          ticket_time_entry_configs: {
            auto_start_timer: false,
            disable_time_tracking_by_status_ids: [4, 5]
          }
        }
      end

      it 'skips enqueueing workers when config changes are not present' do
        config = create(:config, config_type: Config::TYPES[:time_tracking], config: old_config, account_id: @account.id)
        allow_any_instance_of(::UtilityConcerns::CentralService).to receive(:push_to_central_v2)
        allow(config).to receive(:previous_changes).and_return({})
        expect(SidekiqWorker).not_to receive(:enqueue).with(TimeTracking::StopTimersForDisabledStatusesWorker, anything)
        config.update!(config: new_config)
      end
    end
  end
end
