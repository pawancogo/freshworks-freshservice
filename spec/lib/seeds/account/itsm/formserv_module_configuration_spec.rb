# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Seeds::Account::Itsm::FormservModuleConfiguration, type: :model do
  let(:seeder) { described_class.new }
  let(:account) { Account.current }
  let(:model_class) { ::FormservModuleConfiguration }

  describe '#seed', account_mode: :itsm do
    context 'when feature flag is enabled and account is not cloned' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
      end

      it 'creates a FormservModuleConfiguration record' do
        expect do
          seeder.seed
        end.to change(model_class, :count).by(1)
      end

      it 'creates the record with MODE_BOTH write mode' do
        seeder.seed

        config = model_class.find_by(
          module_name: 'Itil::ProblemField',
          account_id: account.id
        )
        expect(config).to be_present
        expect(config.module_name).to eq('Itil::ProblemField')
        expect(config.account_id).to eq(account.id)
        expect(config.write_mode).to eq(model_class::MODE_BOTH)
        expect(config.read_mode).to eq(model_class::MODE_ACTIVE_RECORD)
      end

      it 'logs a success message' do
        allow(Rails.logger).to receive(:info).and_call_original
        seeder.seed
        expect(Rails.logger).to have_received(:info).with(
          include("Seeded FormservModuleConfiguration for account: #{account.id} with module_name: Itil::ProblemField")
        ).at_least(:once)
      end
    end

    context 'when feature flag is disabled' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(false)
      end

      it 'does not create a FormservModuleConfiguration record' do
        expect do
          seeder.seed
        end.not_to change(model_class, :count)
      end
    end

    context 'when account is cloned' do
      before do
        allow(account).to receive(:cloned_account?).and_return(true)
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
      end

      it 'does not create a FormservModuleConfiguration record' do
        expect do
          seeder.seed
        end.not_to change(model_class, :count)
      end
    end

    context 'when configuration already exists' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        model_class.create!(
          module_name: 'Itil::ProblemField',
          account_id: account.id,
          write_mode: model_class::MODE_ACTIVE_RECORD,
          read_mode: model_class::MODE_ACTIVE_RECORD
        )
      end

      it 'does not create a duplicate FormservModuleConfiguration record' do
        expect do
          seeder.seed
        end.not_to change(model_class, :count)
      end
    end

    context 'when creation fails' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        allow(model_class).to receive(:create!).and_raise(StandardError.new('Test error'))
      end

      it 'logs an error message' do
        expect(Rails.logger).to receive(:error).with(
          include("Failed to seed FormservModuleConfiguration for account: #{account.id}")
        )
        seeder.seed
      end

      it 'does not raise an exception' do
        expect do
          seeder.seed
        end.not_to raise_error
      end
    end
  end

  describe '#should_skip_seeding?' do
    context 'when account is cloned' do
      before do
        allow(account).to receive(:cloned_account?).and_return(true)
      end

      it 'returns true' do
        expect(seeder.send(:should_skip_seeding?, 'Itil::ProblemField')).to be true
      end
    end

    context 'when itsm_problem_formserv_migration? is false' do
      before do
        allow(account).to receive(:cloned_account?).and_return(false)
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(false)
      end

      it 'returns true' do
        expect(seeder.send(:should_skip_seeding?, 'Itil::ProblemField')).to be true
      end
    end

    context 'when configuration already exists' do
      before do
        allow(account).to receive(:cloned_account?).and_return(false)
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        model_class.create!(
          module_name: 'Itil::ProblemField',
          account_id: account.id,
          write_mode: model_class::MODE_ACTIVE_RECORD,
          read_mode: model_class::MODE_ACTIVE_RECORD
        )
      end

      it 'returns true' do
        expect(seeder.send(:should_skip_seeding?, 'Itil::ProblemField')).to be true
      end
    end

    context 'when all conditions pass' do
      before do
        allow(account).to receive(:cloned_account?).and_return(false)
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
      end

      it 'returns false' do
        expect(seeder.send(:should_skip_seeding?, 'Itil::ProblemField')).to be false
      end
    end
  end

  describe '#write_mode_for_seeding' do
    context 'when itsm_problem_formserv_migration? is true' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
      end

      it 'returns MODE_BOTH' do
        expect(seeder.send(:write_mode_for_seeding)).to eq(model_class::MODE_BOTH)
      end
    end

    context 'when itsm_problem_formserv_migration? is false' do
      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(false)
      end

      it 'returns MODE_ACTIVE_RECORD' do
        expect(seeder.send(:write_mode_for_seeding)).to eq(model_class::MODE_ACTIVE_RECORD)
      end
    end
  end
end
