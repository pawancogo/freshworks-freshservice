# frozen_string_literal: true
require "#{ROOT}/app/services/workschedule/sync_agents_to_central"
RSpec.describe Workschedule::SyncAgentsToCentral, type: :unit do

  let(:work_schedule) { instance_double('WorkSchedule') }
  let(:user_ids) { [1, 2, 3] }
  let(:agents) { instance_double('ActiveRecord::Relation') }
  let(:account) { instance_double('Account') }
  let(:current_time) { Time.new(2025, 12, 25, 9, 0, 0, '+05:30') }

  subject(:service) { described_class.new(work_schedule: work_schedule) }

  before do
    allow(service).to receive(:current_account).and_return(account)
    allow(work_schedule).to receive_message_chain(:users, :ids).and_return(user_ids)
    allow(account).to receive(:agents).and_return(agents)
    allow(Time).to receive(:zone).and_return(double('TimeZone', now: current_time))
  end

  describe '#initialize' do
    it 'initializes with all arguments provided' do
      expect(service.work_schedule).to eq(work_schedule)
    end
  end

  describe '#call' do
    before do
      allow(agents).to receive(:update_all_in_batches)
    end

    it 'updates agents and pushes them to central' do
      service.call
      expect(account.agents).to have_received(:update_all_in_batches).with(
        { updated_at: current_time },
        { user_id: user_ids },
        { exec_method_name: { push_to_central_v2: nil } }
      )
    end
  end
end
