# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Problem::FormSeedWorker, type: :feature do
  let(:account) { double('Account', id: 1) }
  let(:workspace) { double('Workspace') }
  let(:workspace_map) { { 5 => workspace } }
  let(:args) { { current_account_id: 1, workspace_id: 5 } }

  before do
    allow(Sharding).to receive(:admin_select_shard_of).and_yield
    allow(Account).to receive(:fetch_by_id).with(1).and_return(account)
    allow(account).to receive(:make_current).and_return(account)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(workspace_map)
    allow(workspace).to receive(:make_current)
  end

  describe '.sidekiq_retries_exhausted' do
    let(:msg) { { 'args' => [{ 'current_account_id' => 1, 'workspace_id' => 5 }] } }
    let(:exception) { StandardError.new('final failure') }

    before do
      allow(described_class).to receive(:sidekiq_retry_handler)
    end

    it 'logs the exhausted retry with account and workspace info' do
      expect(Rails.logger).to receive(:tagged).with('ProblemFormSeedWorker').and_yield
      expect(Rails.logger).to receive(:error).with(
        'Retries exhausted for account: 1, workspace: 5 - final failure'
      )

      described_class.sidekiq_retries_exhausted_block.call(msg, exception)
    end

    it 'calls sidekiq_retry_handler' do
      allow(Rails.logger).to receive(:tagged).and_yield
      allow(Rails.logger).to receive(:error)

      expect(described_class).to receive(:sidekiq_retry_handler).with(msg, exception)
      described_class.sidekiq_retries_exhausted_block.call(msg, exception)
    end

    context 'when args are nil' do
      let(:msg) { { 'args' => nil } }
      let(:exception) { nil }

      it 'handles nil gracefully' do
        allow(Rails.logger).to receive(:tagged).and_yield
        expect(Rails.logger).to receive(:error).with('Retries exhausted for account: , workspace:  - ')
        allow(described_class).to receive(:sidekiq_retry_handler)

        described_class.sidekiq_retries_exhausted_block.call(msg, exception)
      end
    end
  end

  describe 'class configuration' do
    it 'inherits from BaseWorker' do
      expect(described_class.superclass).to eq(BaseWorker)
    end

    it 'defines LOG_TAG' do
      expect(described_class::LOG_TAG).to eq('ProblemFormSeedWorker')
    end

    it 'uses the signup queue' do
      expect(described_class.sidekiq_options_hash['queue']).to eq(:signup)
    end

    it 'retries up to 3 times' do
      expect(described_class.sidekiq_options_hash['retry']).to eq(3)
    end
  end

  describe '#perform' do
    before do
      allow(Seeds::Account::Itsm::ProblemGlobalForm).to receive(:call)
      allow_any_instance_of(Seeds::Workspace::Itsm::ProblemForm).to receive(:seed_workspace_problem_form)
    end

    it 'selects the correct shard' do
      expect(Sharding).to receive(:admin_select_shard_of).with(1).and_yield
      described_class.new.perform(args)
    end

    it 'sets the current account' do
      expect(Account).to receive(:fetch_by_id).with(1).and_return(account)
      expect(account).to receive(:make_current)
      described_class.new.perform(args)
    end

    it 'sets the current workspace' do
      expect(workspace).to receive(:make_current)
      described_class.new.perform(args)
    end

    it 'seeds the global form' do
      expect(Seeds::Account::Itsm::ProblemGlobalForm).to receive(:call)
      described_class.new.perform(args)
    end

    it 'seeds the workspace form' do
      seed_instance = double('ProblemFormSeed')
      expect(Seeds::Workspace::Itsm::ProblemForm).to receive(:new)
        .with(workspace_id: 5)
        .and_return(seed_instance)
      expect(seed_instance).to receive(:seed_workspace_problem_form)
      described_class.new.perform(args)
    end

    context 'when workspace_id is the global workspace' do
      let(:args) { { current_account_id: 1, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }
      let(:workspace_map) { { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID => workspace } }

      it 'seeds the global form' do
        expect(Seeds::Account::Itsm::ProblemGlobalForm).to receive(:call)
        described_class.new.perform(args)
      end

      it 'skips seeding the workspace form' do
        expect(Seeds::Workspace::Itsm::ProblemForm).not_to receive(:new)
        described_class.new.perform(args)
      end
    end

    context 'when workspace_id is nil' do
      let(:args) { { current_account_id: 1, workspace_id: nil } }

      before do
        allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({})
      end

      it 'seeds the global form' do
        expect(Seeds::Account::Itsm::ProblemGlobalForm).to receive(:call)
        described_class.new.perform(args)
      end
    end

    context 'when workspace is not found in cache' do
      let(:workspace_map) { {} }

      it 'does not raise and continues seeding' do
        allow(Seeds::Account::Itsm::ProblemGlobalForm).to receive(:call)
        allow_any_instance_of(Seeds::Workspace::Itsm::ProblemForm).to receive(:seed_workspace_problem_form)
        expect { described_class.new.perform(args) }.not_to raise_error
      end
    end

    context 'when execute_seed raises an error' do
      before do
        allow(Seeds::Account::Itsm::ProblemGlobalForm).to receive(:call).and_raise(StandardError, 'seed failure')
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 're-raises the error' do
        expect { described_class.new.perform(args) }.to raise_error(StandardError, 'seed failure')
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Failed problem form seeding/)
        expect { described_class.new.perform(args) }.to raise_error(StandardError)
      end

      it 'reports to NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error).with(
          kind_of(StandardError),
          hash_including(:description)
        )
        expect { described_class.new.perform(args) }.to raise_error(StandardError)
      end
    end
  end

  describe '#seed_global_form (private)' do
    it 'delegates to Seeds::Account::Itsm::ProblemGlobalForm.call' do
      worker = described_class.new
      worker.instance_variable_set(:@account, account)
      expect(Seeds::Account::Itsm::ProblemGlobalForm).to receive(:call)
      worker.send(:seed_global_form)
    end
  end

  describe '#seed_workspace_form (private)' do
    let(:worker) do
      w = described_class.new
      w.instance_variable_set(:@account, account)
      w.instance_variable_set(:@workspace_id, workspace_id)
      w
    end

    context 'when workspace_id is a regular workspace' do
      let(:workspace_id) { 5 }

      it 'creates a ProblemForm seed and calls seed_workspace_problem_form' do
        seed_instance = double('ProblemFormSeed')
        expect(Seeds::Workspace::Itsm::ProblemForm).to receive(:new)
          .with(workspace_id: 5)
          .and_return(seed_instance)
        expect(seed_instance).to receive(:seed_workspace_problem_form)
        worker.send(:seed_workspace_form)
      end
    end

    context 'when workspace_id is the global workspace display id' do
      let(:workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }

      it 'returns early without seeding' do
        expect(Seeds::Workspace::Itsm::ProblemForm).not_to receive(:new)
        worker.send(:seed_workspace_form)
      end
    end
  end

  describe '#log_info (private)' do
    it 'logs with the correct tag' do
      worker = described_class.new
      expect(Rails.logger).to receive(:tagged).with('ProblemFormSeedWorker').and_yield
      expect(Rails.logger).to receive(:info).with('test message')
      worker.send(:log_info, 'test message')
    end
  end

  describe '#log_error (private)' do
    let(:worker) do
      w = described_class.new
      w.instance_variable_set(:@account, account)
      w.instance_variable_set(:@workspace_id, 5)
      w
    end
    let(:error) do
      e = StandardError.new('something broke')
      e.set_backtrace(%w[line1 line2])
      e
    end

    before do
      allow(Rails.logger).to receive(:tagged).with('ProblemFormSeedWorker').and_yield
      allow(NewRelic::Agent).to receive(:notice_error)
    end

    it 'logs the error message with backtrace' do
      worker.send(:log_error, 'Failed', error)

      expect(Rails.logger).to have_received(:tagged).with('ProblemFormSeedWorker')
    end

    it 'reports to NewRelic with account and workspace context' do
      worker.send(:log_error, 'Failed', error)

      expect(NewRelic::Agent).to have_received(:notice_error).with(
        error,
        description: 'Failed - account: 1, workspace: 5'
      )
    end

    context 'when error has no backtrace and account is nil' do
      let(:worker) do
        w = described_class.new
        w.instance_variable_set(:@account, nil)
        w.instance_variable_set(:@workspace_id, 5)
        w
      end
      let(:error) { StandardError.new('no trace') }

      it 'handles nil backtrace gracefully' do
        worker.send(:log_error, 'Failed', error)

        expect(NewRelic::Agent).to have_received(:notice_error).with(
          error,
          description: 'Failed - account: , workspace: 5'
        )
      end
    end
  end
end
