# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe StatusPage::Migrations::DataHandlers::ReadService, type: :serviceobject do
  let(:fst_account_id) { Faker::Number.number(digits: 10).to_i }

  describe '#call' do
    subject { described_class.new(fst_account_id: fst_account_id).call(module_name: module_name) }

    context 'when module name is valid' do
      let(:module_name) { :agents }

      it 'reads the data from the file' do
        expect(CloudAdapter::Storage).to receive(:read).with("#{fst_account_id}/agents.json",
          S3_CONFIG[:freshstatus_migration_bucket], { region: PodConfig['GLOBAL_REGION'] }).and_return('{}')
        subject
      end

      context 'when data is not a valid JSON' do
        let(:json_data) { Faker::Lorem.word }

        it 'raises an exception' do
          expect(CloudAdapter::Storage).to receive(:read).with("#{fst_account_id}/agents.json",
            S3_CONFIG[:freshstatus_migration_bucket], { region: PodConfig['GLOBAL_REGION'] }).and_return(json_data)
          expect { subject }.to raise_error(StatusPage::Exceptions::ImportException, /Failed to read #{module_name} data with error/)
        end

        context 'when default value is provided' do
          subject { described_class.new(fst_account_id: fst_account_id).call(module_name: module_name, default_value: []) }

          it 'returns the default value' do
            expect(CloudAdapter::Storage).to receive(:read).with("#{fst_account_id}/agents.json",
              S3_CONFIG[:freshstatus_migration_bucket], { region: PodConfig['GLOBAL_REGION'] }).and_return(Faker::Lorem.word)
            expect(subject).to eq([])
          end

          it 'does not raise an exception' do
            expect(CloudAdapter::Storage).to receive(:read).with("#{fst_account_id}/agents.json",
              S3_CONFIG[:freshstatus_migration_bucket], { region: PodConfig['GLOBAL_REGION'] }).and_return(Faker::Lorem.word)
            expect { subject }.not_to raise_error
          end
        end
      end
    end

    context 'when module name is invalid' do
      let(:module_name) { Faker::Lorem.word }

      it 'raises an exception' do
        expect { subject }.to raise_error(StatusPage::Exceptions::ImportException, "Failed to read #{module_name} data with error: Invalid module name")
      end
    end
  end
end
