# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Account::Itsm::ProblemGlobalForm, type: :feature do
  let(:account) { double('Account', id: 1, features_included?: false) }
  let(:config) { double('FormservModuleConfiguration') }

  subject(:seeder) { described_class.new }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:formserv_module_configuration_from_cache)
      .with('Itil::ProblemField')
      .and_return(config)
  end

  describe 'class hierarchy' do
    it 'inherits from Seeds::BaseFixture' do
      expect(described_class.superclass).to eq(Seeds::BaseFixture)
    end
  end

  describe '#seed' do
    context 'when feature flag and write mode are both enabled' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        allow(config).to receive(:write_mode_formserv?).and_return(true)
      end

      it 'calls seed_problem_global_form' do
        expect(seeder).to receive(:seed_problem_global_form)
        seeder.seed
      end
    end

    context 'when itsm_problem_formserv_migration? is false' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(false)
      end

      it 'does not seed' do
        expect(seeder).not_to receive(:seed_problem_global_form)
        seeder.seed
      end
    end

    context 'when write_to_formserv? is false' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        allow(config).to receive(:write_mode_formserv?).and_return(false)
      end

      it 'does not seed' do
        expect(seeder).not_to receive(:seed_problem_global_form)
        seeder.seed
      end
    end

    context 'when config is nil' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        allow(account).to receive(:formserv_module_configuration_from_cache)
          .with('Itil::ProblemField')
          .and_return(nil)
      end

      it 'does not seed' do
        expect(seeder).not_to receive(:seed_problem_global_form)
        seeder.seed
      end
    end
  end

  describe '#should_skip_seeding? (private)' do
    context 'when global_problem_form already exists' do
      before do
        allow(account).to receive(:global_problem_form).and_return(double('Form'))
      end

      it 'returns true' do
        expect(seeder.send(:should_skip_seeding?)).to eq(true)
      end
    end

    context 'when problem fields do not exist' do
      let(:relation) { double('Relation', exists?: false) }

      before do
        allow(account).to receive(:global_problem_form).and_return(nil)
        allow(Itil::ProblemField).to receive(:where).with(account_id: 1).and_return(relation)
      end

      it 'returns true' do
        expect(seeder.send(:should_skip_seeding?)).to eq(true)
      end
    end

    context 'when account is a cloned account' do
      let(:relation) { double('Relation', exists?: true) }

      before do
        allow(account).to receive(:global_problem_form).and_return(nil)
        allow(Itil::ProblemField).to receive(:where).with(account_id: 1).and_return(relation)
        allow(account).to receive(:cloned_account?).and_return(true)
      end

      it 'returns true' do
        expect(seeder.send(:should_skip_seeding?)).to eq(true)
      end
    end

    context 'when all conditions pass' do
      let(:relation) { double('Relation', exists?: true) }

      before do
        allow(account).to receive(:global_problem_form).and_return(nil)
        allow(Itil::ProblemField).to receive(:where).with(account_id: 1).and_return(relation)
        allow(account).to receive(:cloned_account?).and_return(false)
      end

      it 'returns false' do
        expect(seeder.send(:should_skip_seeding?)).to eq(false)
      end
    end
  end

  describe '#seed_problem_global_form (private)' do
    let(:relation) { double('Relation', exists?: true) }
    let(:form) { double('Form', id: 42, service_form_id: 'fs-global-123') }
    let(:form_access_service) { double('FormAccessService') }
    let(:fields_provider) { double('DefaultFieldsProvider') }

    before do
      allow(account).to receive(:global_problem_form).and_return(nil)
      allow(Itil::ProblemField).to receive(:where).with(account_id: 1).and_return(relation)
      allow(account).to receive(:cloned_account?).and_return(false)
      allow(::FormService::FormAccess::FormAccessService).to receive(:new).and_return(form_access_service)
      allow(::Problem::FormService::GlobalProblemDefaultFieldsProvider).to receive(:new).and_return(fields_provider)
      allow(fields_provider).to receive(:get_fields).and_return([{ name: 'status' }])
      allow(form_access_service).to receive(:create_form).and_return(form)
      allow(GlobalSidekiqWorker).to receive(:enqueue)
    end

    it 'creates a form via FormAccessService' do
      expect(form_access_service).to receive(:create_form).with(account, [{ name: 'status' }])
      seeder.send(:seed_problem_global_form)
    end

    it 'uses GlobalProblemFormContext' do
      expect(::Itil::GlobalProblemFormContext).to receive(:new).and_call_original
      seeder.send(:seed_problem_global_form)
    end

    it 'logs success' do
      expect(Rails.logger).to receive(:info).with(/Seeded global problem form for account: 1/)
      seeder.send(:seed_problem_global_form)
    end

    it 'enqueues the reconciliation worker after form creation' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Problem::FormservWriteReconciliationWorker,
        hash_including(
          current_account_id: 1,
          use_case: "seed",
          form_scope: "global",
          service_form_id: 'fs-global-123'
        )
      )
      seeder.send(:seed_problem_global_form)
    end

    context 'when reconciliation enqueue fails' do
      before do
        allow(GlobalSidekiqWorker).to receive(:enqueue)
          .with(Problem::FormservWriteReconciliationWorker, anything)
          .and_raise(StandardError, 'redis down')
      end

      it 'logs the error and does not raise' do
        expect(Rails.logger).to receive(:error).with(/Failed to enqueue global seed reconciliation/)
        expect { seeder.send(:seed_problem_global_form) }.not_to raise_error
      end
    end

    context 'when an error occurs' do
      before do
        allow(form_access_service).to receive(:create_form).and_raise(StandardError, 'db error')
      end

      it 'logs the error and does not raise' do
        expect(Rails.logger).to receive(:error).with(/Failed to seed global problem form/)
        expect { seeder.send(:seed_problem_global_form) }.not_to raise_error
      end
    end
  end

  describe '#write_to_formserv? (private)' do
    context 'when config write_mode_formserv? is true' do
      before { allow(config).to receive(:write_mode_formserv?).and_return(true) }

      it 'returns true' do
        expect(seeder.send(:write_to_formserv?)).to eq(true)
      end
    end

    context 'when config write_mode_formserv? is false' do
      before { allow(config).to receive(:write_mode_formserv?).and_return(false) }

      it 'returns false' do
        expect(seeder.send(:write_to_formserv?)).to eq(false)
      end
    end

    context 'when config is nil' do
      before do
        allow(account).to receive(:formserv_module_configuration_from_cache)
          .with('Itil::ProblemField')
          .and_return(nil)
      end

      it 'returns false' do
        expect(seeder.send(:write_to_formserv?)).to eq(false)
      end
    end
  end
end
