# frozen_string_literal: true

require "#{ROOT}/lib/service_objects/user/assign_work_schedule.rb"
RSpec.describe ServiceObjects::User::AssignWorkSchedule, type: :unit do
  let(:default_schedule) { instance_double('WorkSchedule', id: 99) }
  let(:account) { instance_double('Account', id: 1, default_work_schedule: default_schedule, itsm_agent_availability?: true) }
  let(:all_users) { instance_double('UserRelation') }

  subject { described_class.new(account: account, agent_user_ids: [1, 2, 3], work_schedule_id: default_schedule.id) }

  before do
    stub_const('BaseRedis', Class.new)
    stub_const('Rails', Module.new)
    stub_const('Agent', Class.new)
    stub_const('MemcacheKeys', Class.new)
    allow(Rails).to receive(:logger).and_return(double('Logger', tagged: nil, error: nil))
    allow(account).to receive(:all_users).and_return(all_users)
  end

  describe '#seed_data' do
    context 'when everything succeeds' do
      before do
        allow(all_users).to receive_message_chain(:technicians, :ids).and_return([1, 2, 3])
        allow(BaseRedis).to receive(:smembers).and_return([4, 5])
        allow(all_users).to receive(:update_all_in_batches)
        allow(MemcacheKeys).to receive(:key)
        allow(MemcacheKeys).to receive(:delete_from_cache)
      end

      it 'resets technician schedules if itsm_agent_availability? is true' do
        expect(all_users).to receive(:update_all_in_batches).with(
          {work_schedule_id: 99}, {id: [1, 2, 3]}, { exec_method_name: {push_to_central_v2: nil, update_agent_availability: nil}}
        )
        subject.seed_data
      end

      it 'resets technician schedules if itsm_agent_availability? is false' do
        allow(account).to receive(:itsm_agent_availability?).and_return(false)
        expect(all_users).to receive(:update_all_in_batches).with({work_schedule_id: 99}, {id: [1, 2, 3]}, {})
        subject.seed_data
      end

      it 'clears agent cache' do
        expect(MemcacheKeys).to receive(:delete_from_cache).with(
          MemcacheKeys.key(:agents, account.id)
        )
        subject.seed_data
      end

      it 'resets requester/pm schedules if itsm_agent_availability? is true' do
        expect(all_users).to receive(:update_all_in_batches).with(
          {work_schedule_id: 99}, {id: [1, 2, 3]},  { exec_method_name: {push_to_central_v2: nil, update_agent_availability: nil}}
        )
        subject.seed_data
      end

      it 'resets requester/pm schedules if itsm_agent_availability? is false' do
        allow(account).to receive(:itsm_agent_availability?).and_return(false)
        expect(all_users).to receive(:update_all_in_batches).with({work_schedule_id: 99}, {id: [1, 2, 3]}, {})
        subject.seed_data
      end
    end

    context 'when an exception is raised' do
      before do
        allow(all_users).to receive(:update_all_in_batches).and_raise(StandardError.new('error'))
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error and does not raise' do
        expect { subject.seed_data }.not_to raise_error
        expect(Rails.logger).to have_received(:error).with(
          "Error in seeding work_schedule_id for agents #{account.id} => error"
        )
      end
    end
    describe '#update_batch_agent_options' do
      it 'returns correct options hash' do
        expected = {
          exec_method_name: { push_to_central_v2: nil, update_agent_availability: nil }
        }

        result = subject.send(:update_batch_agent_options)

        expect(result).to eq(expected)
      end
    end
  end
end
