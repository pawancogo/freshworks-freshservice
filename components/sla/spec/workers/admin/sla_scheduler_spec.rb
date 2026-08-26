# frozen_string_literal: true
require_relative '../../spec_helper'

describe Admin::SlaScheduler do

  setup :activate_authlogic

  it { is_expected.to be_processed_in :sla_scheduler }

  it 'should return the sla tasks' do
    obj = Admin::SlaScheduler.new
    obj.perform({ subscription_type: :trial })
    response = obj.safe_send(:tasks)
    expect(response).to eql(Admin::SlaScheduler::SLA_TASKS)
  end

  context '#perform' do
    before do
      allow(AccountIterator).to receive(:each).and_yield(@account)
      allow_any_instance_of(Account).to receive(:change_sla_policy_enabled?).and_return(true)
    end
    it 'should queue Admin::TrialSlaWorker for trial_sla tickets' do
      Sidekiq::Worker.clear_all
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial })
      expect(Admin::TrialSlaWorker.jobs.size > 0).to eq(true)
    end

    it 'should queue Admin::SlaWorker for paid sla tickets' do
      Sidekiq::Worker.clear_all
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :paid })
      expect(Admin::SlaWorker.jobs.size > 0).to eq(true)
    end

    it 'should queue Admin::FreeSlaWorker for free sla tickets' do
      Sidekiq::Worker.clear_all
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :free })
      expect(Admin::FreeSlaWorker.jobs.size > 0).to eq(true)
    end

    it 'should queue Admin::TrialSlaWorker for trial_sla changes' do
      Sidekiq::Worker.clear_all
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :change })
      expect(Admin::TrialSlaWorker.jobs.size > 0).to eq(true)
    end

    it 'should queue Admin::SlaWorker for paid sla changes' do
      Sidekiq::Worker.clear_all
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :paid, module_type: :change })
      expect(Admin::SlaWorker.jobs.size > 0).to eq(true)
    end

    it 'should queue Admin::FreeSlaWorker for free sla changes' do
      Sidekiq::Worker.clear_all
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :free, module_type: :change })
      expect(Admin::FreeSlaWorker.jobs.size > 0).to eq(true)
    end

    it 'when different job id is enqueued it need to update the db' do
      Sidekiq::Worker.clear_all
      obj = Admin::SlaScheduler.new
      allow_any_instance_of(Admin::JobScheduler ).to receive(:jid).and_return('123456789')
      obj.perform({ subscription_type: :free, module_type: :change })
      allow_any_instance_of(Admin::JobScheduler ).to receive(:jid).and_return('987654321')
      obj.perform({ subscription_type: :free, module_type: :change })
      expect(Admin::FreeSlaWorker.jobs.size > 0).to eq(true)
    end

    context '#problem_sla_execution' do
      before do
        allow(AccountIterator).to receive(:each).and_yield(@account)
        allow(@account).to receive(:problem_sla_policy_enabled?).and_return(true)
      end
      it 'should queue Admin::TrialSlaWorker for trial_sla problems' do
        Sidekiq::Worker.clear_all
        obj = Admin::SlaScheduler.new
        obj.perform({ subscription_type: :trial, module_type: :problem })
        expect(Admin::TrialSlaWorker.jobs.size > 0).to eq(true)
      end

      it 'should queue Admin::SlaWorker for paid sla problems' do
        Sidekiq::Worker.clear_all
        obj = Admin::SlaScheduler.new
        obj.perform({ subscription_type: :paid, module_type: :problem })
        expect(Admin::SlaWorker.jobs.size > 0).to eq(true)
      end

      it 'should queue Admin::FreeSlaWorker for free sla problems' do
        Sidekiq::Worker.clear_all
        obj = Admin::SlaScheduler.new
        obj.perform({ subscription_type: :free, module_type: :problem })
        expect(Admin::FreeSlaWorker.jobs.size > 0).to eq(true)
      end
    end
  end

  it 'should return the module type' do
    obj = Admin::SlaScheduler.new
    obj.perform({ subscription_type: :trial })
    response = obj.safe_send(:module_type)
    expect(response).to be(:ticket)
  end

  it 'should return the module_type for change' do
    obj = Admin::SlaScheduler.new
    obj.perform({ subscription_type: :trial, module_type: :change })
    response = obj.safe_send(:module_type)
    expect(response).to be(:change)
  end

  it 'should return the module_type for problem' do
    obj = Admin::SlaScheduler.new
    obj.perform({ subscription_type: :trial, module_type: :problem })
    response = obj.safe_send(:module_type)
    expect(response).to be(:problem)
  end

  it 'should return job_type as sla' do
    obj = Admin::SlaScheduler.new
    obj.perform({ subscription_type: :trial })
    response = obj.safe_send(:job_type)
    expect(response).to be(:sla)
  end

  context '#populate_joins_and_conditions' do
    it 'should return the joins and conditions for ticket' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial })
      response = obj.safe_send(:populate_joins_and_conditions)
      expect(response).to eql([[:subscription], "Ubx::Constants::#{:trial.to_s.upcase}_ACCOUNTS_CONDITION".constantize])
    end

    it 'should return the joins and conditions for change' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :change })
      response = obj.safe_send(:populate_joins_and_conditions)
      expect(response).to eql([[:subscription, :features], " #{"Ubx::Constants::#{:trial.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' "])
    end

    it 'should return the joins and conditions for problem' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :problem })
      response = obj.safe_send(:populate_joins_and_conditions)
      expect(response).to eql([[:subscription, :features], " #{"Ubx::Constants::#{:trial.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' "])
    end
  end

  context '#populate_account_iterator_options' do
    it 'should populate the joins and conditions for trial' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription])
      expect(obj.args[:account_iterator][:conditions]).to eql("Ubx::Constants::#{:trial.to_s.upcase}_ACCOUNTS_CONDITION".constantize)
    end

    it 'should populate the joins and conditions for trial change' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :change })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription, :features])
      expect(obj.args[:account_iterator][:conditions]).to eql(" #{"Ubx::Constants::#{:trial.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' ")
    end

    it 'should populate the joins and conditions for paid' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :paid })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription])
      expect(obj.args[:account_iterator][:conditions]).to eql("Ubx::Constants::#{:paid.to_s.upcase}_ACCOUNTS_CONDITION".constantize)
    end

    it 'should populate the joins and conditions for free' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :free })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription])
      expect(obj.args[:account_iterator][:conditions]).to eql("Ubx::Constants::#{:free.to_s.upcase}_ACCOUNTS_CONDITION".constantize)
    end

    it 'should populate the joins and conditions for paid change' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :paid, module_type: :change })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription, :features])
      expect(obj.args[:account_iterator][:conditions]).to eql(" #{"Ubx::Constants::#{:paid.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' ")
    end

    it 'should populate the joins and conditions for free change' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :free, module_type: :change })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription, :features])
      expect(obj.args[:account_iterator][:conditions]).to eql(" #{"Ubx::Constants::#{:free.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' ")
    end

    it 'should populate the joins and conditions for trial problem' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :problem })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription, :features])
      expect(obj.args[:account_iterator][:conditions]).to eql(" #{"Ubx::Constants::#{:trial.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' ")
    end

    it 'should populate the joins and conditions for paid problem' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :paid, module_type: :problem })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription, :features])
      expect(obj.args[:account_iterator][:conditions]).to eql(" #{"Ubx::Constants::#{:paid.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' ")
    end

    it 'should populate the joins and conditions for free problem' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :free, module_type: :problem })
      expect(obj.args[:account_iterator][:joins]).to eql([:subscription, :features])
      expect(obj.args[:account_iterator][:conditions]).to eql(" #{"Ubx::Constants::#{:free.to_s.upcase}_ACCOUNTS_CONDITION".constantize.first} and features.type = 'ItilModulesFeature' ")
    end
  end

  context '#worker_args' do
    it 'should return the worker args' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial })
      response = obj.safe_send(:worker_args)
      expect(response).to eql({ module_type: :ticket })
    end

    it 'should return the worker args for change' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :change })
      response = obj.safe_send(:worker_args)
      expect(response).to eql({ module_type: :change })
    end

    it 'should return the worker args for problem' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :problem })
      response = obj.safe_send(:worker_args)
      expect(response).to eql({ module_type: :problem })
    end
  end

  context '#tasks' do
    it 'should return the tasks' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial })
      response = obj.safe_send(:tasks)
      expect(response).to eql(Admin::SlaScheduler::SLA_TASKS)
    end

    it 'should return the tasks for change' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :change })
      response = obj.safe_send(:tasks)
      expect(response).to eql(Admin::SlaScheduler::SLA_TASKS)
    end

    it 'should return the tasks for problem' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :problem })
      response = obj.safe_send(:tasks)
      expect(response).to eql(Admin::SlaScheduler::SLA_TASKS)
    end
  end

  context '#task' do
    it 'should return the task' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial })
      response = obj.safe_send(:task)
      expect(response).to eql(Admin::SlaScheduler::SLA_TASKS[:trial])
    end

    it 'should return the task for change' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :change })
      response = obj.safe_send(:task)
      expect(response).to eql(Admin::SlaScheduler::SLA_TASKS[:trial])
    end

    it 'should return the task for problem' do
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial, module_type: :problem })
      response = obj.safe_send(:task)
      expect(response).to eql(Admin::SlaScheduler::SLA_TASKS[:trial])
    end
  end

  context 'when mocking RecurringJobsStatus.can_skip_job_enqueue?' do
    before do
      allow(RecurringJobsStatus).to receive(:can_skip_job_enqueue?).and_return(true)
      allow(Admin::JobScheduler).to receive(:ws_specific_enqueue?).and_return(true)

    end

    it 'should skip job enqueue when can_skip_job_enqueue? returns true' do
      Sidekiq::Worker.clear_all
      obj = Admin::SlaScheduler.new
      obj.perform({ subscription_type: :trial })
      # Assuming the job should not be enqueued when can_skip_job_enqueue? returns true
      expect(Admin::TrialSlaWorker.jobs.size).to eq(0)
    end
  end
end
