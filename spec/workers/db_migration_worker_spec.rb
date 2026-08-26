
# frozen_string_literal: true
require 'rails_helper'

unless Rails.env.production?
  RSpec.describe DbMigrationWorker, type: :worker do
    let(:worker) { described_class.new }
    let(:basic_args) do
      {
        action: :fs_flag_sync,
        erm_flags: %w[feature_flag_1 feature_flag_2],
        user_id: 12345,
        stack: 'production'
      }
    end

    describe '#db_migration_reverse_sync' do
      before do
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        allow(worker).to receive(:down_migration)
        allow(worker).to receive(:up_migration)
      end

      context 'when migration file is found and down_up_mig is true' do
        let(:version) { 1234 }
        let(:args) do
          {
            action: :fs_db_migrate,
            versions: [version],
            down_up_mig: 'true',
            stack: 'staging'
          }
        end

        it 'globs the migration file and runs down then up migration' do
          worker.instance_variable_set(:@args, args)
          allow(Dir).to receive(:[]).and_call_original
          allow(Dir).to receive(:[])
            .with(a_string_matching(%r{db/migrate/#{version}\*\.rb\z}))
            .and_return(["db/migrate/#{version}_test_migration.rb"])

          worker.send(:db_migration_reverse_sync)

          expect(worker).to have_received(:down_migration).with("db/migrate/#{version}_test_migration.rb", version)
          expect(worker).to have_received(:up_migration).with("db/migrate/#{version}_test_migration.rb", version)
          updated_args = worker.instance_variable_get(:@args)
          expect(updated_args[:file_path]).to eq('/tmp/internal-slack-bot/db-migration')
          expect(updated_args[:file_name]).to eq('staging.txt')
        end
      end

      context "when migration file is found and down_up_mig isn't true" do
        let(:version) { 5678 }
        let(:args) do
          {
            action: :fs_db_migrate,
            versions: [version],
            down_up_mig: 'false',
            stack: 'production'
          }
        end

        it 'runs only up migration' do
          worker.instance_variable_set(:@args, args)
          allow(Dir).to receive(:[]).and_call_original
          allow(Dir).to receive(:[])
            .with(a_string_matching(%r{db/migrate/#{version}\*\.rb\z}))
            .and_return(["db/migrate/#{version}_another_migration.rb"])

          worker.send(:db_migration_reverse_sync)

          expect(worker).not_to have_received(:down_migration)
          expect(worker).to have_received(:up_migration).with("db/migrate/#{version}_another_migration.rb", version)
        end
      end

      context 'when no migration file is found' do
        let(:version) { 9012 }
        let(:args) do
          {
            action: :fs_db_migrate,
            versions: [version],
            down_up_mig: 'true',
            stack: 'staging'
          }
        end

        it 'skips migrations when glob finds nothing' do
          worker.instance_variable_set(:@args, args)
          allow(Dir).to receive(:[]).and_call_original
          allow(Dir).to receive(:[])
            .with(a_string_matching(%r{db/migrate/#{version}\*\.rb\z}))
            .and_return([])

          worker.send(:db_migration_reverse_sync)

          expect(worker).not_to have_received(:down_migration)
          expect(worker).not_to have_received(:up_migration)
        end
      end
    end

    describe 'sidekiq configuration' do
      it { is_expected.to be_processed_in :internal_staging_bots }

      it 'has correct retry count' do
        expect(described_class.get_sidekiq_options['retry']).to eq(2)
      end
    end

    describe '#perform' do
      before do
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        allow(File).to receive(:delete)
      end

      context 'when action is fs_flag_sync' do
        it 'calls fs_flag_sync method' do
          allow(worker).to receive(:fs_flag_sync)

          worker.perform(basic_args)

          expect(worker).to have_received(:fs_flag_sync)
        end
      end

      context 'when an exception occurs' do
        let(:error_message) { 'Test error message' }

        before do
          allow(worker).to receive(:fs_flag_sync).and_raise(StandardError.new(error_message))
        end

        it 'logs the exception' do
          worker.perform(basic_args)

          expect(Rails.logger).to have_received(:error).with("Exeption occured during db migrate - #{error_message}")
        end

        it 'continues execution and handles the error gracefully' do
          expect { worker.perform(basic_args) }.not_to raise_error
        end
      end

      context 'with file cleanup' do
        let(:file_path) { '/tmp/test_file.txt' }
        let(:args_with_file) { basic_args.merge(full_file_path: file_path) }

        it 'deletes the file in ensure block when file path exists' do
          allow(worker).to receive(:fs_flag_sync)

          worker.perform(args_with_file)

          expect(File).to have_received(:delete).with(file_path)
        end

        it 'does not attempt to delete file when file path is nil' do
          allow(worker).to receive(:fs_flag_sync)

          worker.perform(basic_args)

          expect(File).not_to have_received(:delete)
        end
      end
    end

    describe '#fs_flag_sync' do
      let(:plans_list) { [:starter, :growth, :pro, :enterprise] }

      before do
        # Mock the constants and methods
        stub_const('Erm::Base::NEW_SIGNUPS', 'new_signups')
        allow(Erm::Store).to receive(:cleanup)
        allow(Erm).to receive(:enable)
        allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)

        # Mock API_CONFIG_TOOLS
        stub_const('API_CONFIG_TOOLS', { freshops_url: 'http://test-freshops.com' })

        # Set up instance variables
        worker.instance_variable_set(:@args, basic_args.dup)
      end

      context 'when all flags are successfully enabled' do
        it 'successfully enables all flags' do
          worker.send(:fs_flag_sync)

          expect(Erm::Store).to have_received(:cleanup).with('new_signups').once
          expect(Erm).to have_received(:enable).with({ feature: 'feature_flag_1', level: 'plan', plans: plans_list })
          expect(Erm).to have_received(:enable).with({ feature: 'feature_flag_2', level: 'plan', plans: plans_list })
        end

        it 'sets up_flags correctly' do
          worker.send(:fs_flag_sync)

          args = worker.instance_variable_get(:@args)
          expect(args[:up_flags]).to eq(%w[feature_flag_1 feature_flag_2])
          expect(args[:errored_flags]).to eq([])
        end

        it 'makes API call to internal tools' do
          worker.send(:fs_flag_sync)

          args = worker.instance_variable_get(:@args)
          expect(Fdadmin::ApiCallsToInternalTools).to have_received(:make_api_request_to_internal_tools)
            .with(:post, args, :send_flag_sync_report, 'http://test-freshops.com')
        end

        it 'logs the start of fs_flag_sync' do
          worker.send(:fs_flag_sync)

          expect(Rails.logger).to have_received(:info).with("inside - fs_flag_sync - args - #{basic_args.inspect}")
        end
      end

      context 'when some flags fail to enable' do
        let(:error_message) { 'Failed to enable flag' }

        before do
          allow(Erm).to receive(:enable).with({ feature: 'feature_flag_1', level: 'plan', plans: plans_list })
                                        .and_raise(StandardError.new(error_message))
          allow(Erm).to receive(:enable).with({ feature: 'feature_flag_2', level: 'plan', plans: plans_list })
        end

        it 'handles partial failures correctly' do
          worker.send(:fs_flag_sync)

          args = worker.instance_variable_get(:@args)
          expect(args[:up_flags]).to eq(['feature_flag_2'])
          expect(args[:errored_flags]).to eq(['feature_flag_1'])
        end

        it 'logs errors for failed flags' do
          worker.send(:fs_flag_sync)

          expect(Rails.logger).to have_received(:error)
            .with("Exception in enabling flags or features feature_flag_1: #{error_message}")
        end

        it 'continues processing remaining flags after an error' do
          worker.send(:fs_flag_sync)

          expect(Erm).to have_received(:enable).with({ feature: 'feature_flag_2', level: 'plan', plans: plans_list })
        end
      end

      context 'when all flags fail to enable' do
        let(:error_message) { 'Failed to enable flag' }

        before do
          allow(Erm).to receive(:enable).and_raise(StandardError.new(error_message))
        end

        it 'handles complete failure correctly' do
          worker.send(:fs_flag_sync)

          args = worker.instance_variable_get(:@args)
          expect(args[:up_flags]).to eq([])
          expect(args[:errored_flags]).to eq(%w[feature_flag_1 feature_flag_2])
        end

        it 'still makes API call even when all flags fail' do
          worker.send(:fs_flag_sync)

          args = worker.instance_variable_get(:@args)
          expect(Fdadmin::ApiCallsToInternalTools).to have_received(:make_api_request_to_internal_tools)
            .with(:post, args, :send_flag_sync_report, 'http://test-freshops.com')
        end
      end

      context 'with different flag configurations' do
        it 'handles empty flags array' do
          worker.instance_variable_set(:@args, basic_args.merge(erm_flags: []))

          worker.send(:fs_flag_sync)

          args = worker.instance_variable_get(:@args)
          expect(args[:up_flags]).to eq([])
          expect(args[:errored_flags]).to eq([])
          expect(Erm).not_to have_received(:enable)
        end

        it 'handles single flag' do
          worker.instance_variable_set(:@args, basic_args.merge(erm_flags: ['single_flag']))

          worker.send(:fs_flag_sync)

          expect(Erm::Store).to have_received(:cleanup).with('new_signups').once
          expect(Erm).to have_received(:enable).with({ feature: 'single_flag', level: 'plan', plans: plans_list })

          args = worker.instance_variable_get(:@args)
          expect(args[:up_flags]).to eq(['single_flag'])
        end

        it 'handles many flags' do
          many_flags = (1..10).map { |i| "flag_#{i}" }
          worker.instance_variable_set(:@args, basic_args.merge(erm_flags: many_flags))

          worker.send(:fs_flag_sync)

          expect(Erm::Store).to have_received(:cleanup).with('new_signups').once
          args = worker.instance_variable_get(:@args)
          expect(args[:up_flags]).to eq(many_flags)
        end
      end

      context 'with different plan configurations' do
        it 'always uses the correct plans list' do
          worker.send(:fs_flag_sync)

          expect(Erm).to have_received(:enable).with({ feature: 'feature_flag_1', level: 'plan', plans: [:starter, :growth, :pro, :enterprise] })
          expect(Erm).to have_received(:enable).with({ feature: 'feature_flag_2', level: 'plan', plans: [:starter, :growth, :pro, :enterprise] })
        end
      end

      context 'error handling with Erm::Store.cleanup' do
        before do
          allow(Erm::Store).to receive(:cleanup).and_raise(StandardError.new('Cleanup failed'))
        end

        it 'raises error when cleanup fails' do
          expect { worker.send(:fs_flag_sync) }.to raise_error(StandardError, 'Cleanup failed')
        end
      end

      context 'API call failure' do
        before do
          allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools)
                                                 .and_raise(StandardError.new('API call failed'))
        end

        it 'raises the API error without handling it' do
          expect { worker.send(:fs_flag_sync) }.to raise_error(StandardError, 'API call failed')
        end
      end
    end

    describe 'integration test' do
      let(:full_args) do
        {
          action: :fs_flag_sync,
          erm_flags: %w[integration_flag_1 integration_flag_2],
          user_id: 67890,
          stack: 'staging'
        }
      end

      before do
        stub_const('Erm::Base::NEW_SIGNUPS', 'new_signups')
        allow(Erm::Store).to receive(:cleanup)
        allow(Erm).to receive(:enable)
        allow(Fdadmin::ApiCallsToInternalTools).to receive(:make_api_request_to_internal_tools)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:error)
        stub_const('API_CONFIG_TOOLS', { freshops_url: 'http://integration-test.com' })
      end

      it 'processes the complete workflow' do
        worker.perform(full_args)

        expect(Erm::Store).to have_received(:cleanup).with('new_signups').once
        expect(Erm).to have_received(:enable).exactly(4).times
        expect(Fdadmin::ApiCallsToInternalTools).to have_received(:make_api_request_to_internal_tools)
      end
    end
  end
end
