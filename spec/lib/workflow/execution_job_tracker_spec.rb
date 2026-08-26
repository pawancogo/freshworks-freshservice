# frozen_string_literal: false

require 'spec_helper'

describe Workflow::ExecutionJobTracker, type: :helper do
  include TicketHelper

  before(:each) do
    @account.reload
    @account.make_current
    @evaluate_on = create_ticket
    @workflow_id = Random.rand(1000)
    @execution_tracker = Workflow::ExecutionJobTracker.new(@evaluate_on, @workflow_id, {})
    allow_any_instance_of(Account).to receive(:er_wf_execution_job_id?).and_return(true)
  end

  describe '#initialize' do
    it 'should initialize with evaluate_on and workflow_id' do
      expect(@execution_tracker.evaluate_on).to eq(@evaluate_on)
      expect(@execution_tracker.workflow_id).to eq(@workflow_id)
    end
  end

  describe '#store_job_id' do
    it 'should store a UUID in Redis' do
      allow(SecureRandom).to receive(:uuid).and_return('test-uuid')
      @execution_tracker.store_job_id
      stored_id = BaseRedis.get_key(@execution_tracker.send(:job_id_redis_key))
      expect(stored_id).to eq('test-uuid')
    end

    context 'when logging the Redis key with TaggedLogger' do
      it 'passes evaluate_on.id when evaluate_on is present' do
        allow(SecureRandom).to receive(:uuid).and_return('test-uuid')
        expect(::Utils::TaggedLogger).to receive(:info).with(
          a_string_including('Job ID Redis key formed during store_job_id is '),
          @evaluate_on.id
        )
        @execution_tracker.store_job_id
      end

      it 'passes nil when evaluate_on is nil' do
        tracker_with_nil_evaluate_on = Workflow::ExecutionJobTracker.new(nil, @workflow_id, {})
        allow(tracker_with_nil_evaluate_on).to receive(:job_id_redis_key).and_return('spec_store_key')
        allow(SecureRandom).to receive(:uuid).and_return('test-uuid')
        expect(::Utils::TaggedLogger).to receive(:info).with(
          a_string_including('Job ID Redis key formed during store_job_id is ', 'spec_store_key'),
          nil
        )
        tracker_with_nil_evaluate_on.store_job_id
      end
    end
  end

  describe '#load_job_id' do
    it 'should load stored job id from Redis' do
      stored_uuid = 'test-uuid-123'
      BaseRedis.set_key(@execution_tracker.send(:job_id_redis_key), stored_uuid)
      expect(@execution_tracker.load_job_id).to eq(stored_uuid)
    end

    it 'should return nil if no job id exists' do
      BaseRedis.remove_key(@execution_tracker.send(:job_id_redis_key))
      expect(@execution_tracker.load_job_id).to be_nil
    end

    context 'when logging the Redis key with TaggedLogger' do
      it 'passes evaluate_on.id when evaluate_on is present' do
        expect(::Utils::TaggedLogger).to receive(:info).with(
          a_string_including('Job ID Redis key formed during load_job_id is '),
          @evaluate_on.id
        )
        @execution_tracker.load_job_id
      end

      it 'passes nil when evaluate_on is nil' do
        tracker_with_nil_evaluate_on = Workflow::ExecutionJobTracker.new(nil, @workflow_id, {})
        allow(tracker_with_nil_evaluate_on).to receive(:job_id_redis_key).and_return('spec_load_key')
        expect(::Utils::TaggedLogger).to receive(:info).with(
          a_string_including('Job ID Redis key formed during load_job_id is ', 'spec_load_key'),
          nil
        )
        tracker_with_nil_evaluate_on.load_job_id
      end
    end
  end

  describe '#clear_job_id' do
    it 'should remove job id from Redis' do
      stored_uuid = 'test-uuid-123'
      redis_key = @execution_tracker.send(:job_id_redis_key)
      BaseRedis.set_key(redis_key, stored_uuid)

      @execution_tracker.clear_job_id
      expect(BaseRedis.get_key(redis_key)).to be_nil
    end

    context 'when logging the Redis key with TaggedLogger' do
      it 'passes evaluate_on.id when evaluate_on is present' do
        expect(::Utils::TaggedLogger).to receive(:info).with(
          a_string_including('Job ID Redis key formed during clear_job_id is '),
          @evaluate_on.id
        )
        @execution_tracker.clear_job_id
      end

      it 'passes nil when evaluate_on is nil' do
        tracker_with_nil_evaluate_on = Workflow::ExecutionJobTracker.new(nil, @workflow_id, {})
        allow(tracker_with_nil_evaluate_on).to receive(:job_id_redis_key).and_return('spec_clear_key')
        expect(::Utils::TaggedLogger).to receive(:info).with(
          a_string_including('Job ID Redis key formed during clear_job_id is ', 'spec_clear_key'),
          nil
        )
        tracker_with_nil_evaluate_on.clear_job_id
      end
    end
  end

  describe '#job_id_redis_key' do
    context 'when workflow_id is blank' do
      before do
        @tracker_without_workflow = Workflow::ExecutionJobTracker.new(@evaluate_on, nil, {tracker_method: 'test_spec'})
      end

      it 'should use older key format' do
        expected_key = Itil::RedisKeys::WF_JID % {
          account_id: Account.current.id,
          mod: @evaluate_on.class.name,
          mod_id: @evaluate_on.display_id
        }
        expect(@tracker_without_workflow.send(:job_id_redis_key)).to eq(expected_key)
      end

      it 'should log using older key version1' do
        expect(Rails.logger).to receive(:info).with(/\[OLD_JID_DEPRECATION\] Using older key #version1/)
        @tracker_without_workflow.send(:job_id_redis_key)
      end
    end

    context 'when workflow_id is present' do
      context 'with existing older key' do
        before do
          @older_key = Itil::RedisKeys::WF_JID % {
            account_id: Account.current.id,
            mod: @evaluate_on.class.name,
            mod_id: @evaluate_on.display_id
          }
          @new_key = Itil::RedisKeys::WF_JOB_ID % {
            account_id: Account.current.id,
            mod: @evaluate_on.class.name,
            mod_id: @evaluate_on.display_id,
            workflow_id: @workflow_id
          }
          BaseRedis.set_key(@older_key, 'old-uuid')
        end

        it 'should migrate data from older key to new key' do
          expect(@execution_tracker).to receive(:migrate_older_key).with(@older_key, @new_key)
          @execution_tracker.send(:job_id_redis_key)
        end

        it 'should use new key format after migration' do
          result = @execution_tracker.send(:job_id_redis_key)
          expect(result).to eq(@new_key)
        end
      end

      context 'with existing new key' do
        before do
          @new_key = @execution_tracker.send(:job_id_redis_key_new)
          BaseRedis.set_key(@new_key, 'new-uuid')
        end

        it 'should use new key format' do
          expect(@execution_tracker.send(:job_id_redis_key)).to eq(@new_key)
        end

        it 'should log using older key version2' do
          expect(Rails.logger).to receive(:info).with(/\[OLD_JID_DEPRECATION\] Using older key #version2/)
          @execution_tracker.send(:job_id_redis_key)
        end
      end

      context 'with Current.wf_jid' do
        before do
          allow(Current).to receive(:wf_jid).and_return('current-jid')
        end

        it 'should use execution job id format' do
          expected_key = Itil::RedisKeys::WORKFLOW_EXECUTION_ID % {
            account_id: Account.current.id,
            jid: 'current-jid',
            workflow_id: @workflow_id
          }
          expect(@execution_tracker.send(:job_id_redis_key)).to eq(expected_key)
        end
      end

      context 'when Current.wf_jid is blank' do
        before do
          allow(Current).to receive(:wf_jid).and_return(nil)
        end

        it 'should use new key format' do
          new_key = @execution_tracker.send(:job_id_redis_key_new)
          expect(@execution_tracker.send(:job_id_redis_key)).to eq(new_key)
        end

        it 'should log wf_jid blank message' do
          expect(Rails.logger).to receive(:info).with(/\[OLD_JID_DEPRECATION\] Using older key as wf_jid is blank/)
          @execution_tracker.send(:job_id_redis_key)
        end
      end
    end
  end

  describe '#migrate_older_key' do
    it 'should copy data from older key to new key and delete older key' do
      older_key = 'old_key'
      new_key = 'new_key'
      stored_value = 'test-value'

      BaseRedis.set_key(older_key, stored_value)
      @execution_tracker.send(:migrate_older_key, older_key, new_key)

      expect(BaseRedis.get_key(new_key)).to eq(stored_value)
      expect(BaseRedis.get_key(older_key)).to be_nil
    end
  end

  describe '#job_id_redis_key_new' do
    it 'should generate correct new format key' do
      expected_key = Itil::RedisKeys::WF_JOB_ID % {
        account_id: Account.current.id,
        mod: @evaluate_on.class.name,
        mod_id: @evaluate_on.display_id,
        workflow_id: @workflow_id
      }
      expect(@execution_tracker.send(:job_id_redis_key_new)).to eq(expected_key)
    end
  end

  describe '#execution_job_id' do
    it 'should generate correct execution job id format' do
      allow(Current).to receive(:wf_jid).and_return('test-jid')
      expected_key = Itil::RedisKeys::WORKFLOW_EXECUTION_ID % {
        account_id: Account.current.id,
        jid: 'test-jid',
        workflow_id: @workflow_id
      }
      expect(@execution_tracker.send(:execution_job_id_key)).to eq(expected_key)
    end
  end
end
