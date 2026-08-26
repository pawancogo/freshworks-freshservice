# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe StatusPage::Migrations::DataHandlers::WriteService, type: :serviceobject do
  let(:fst_account_id) { Faker::Number.number(digits: 10).to_i }

  describe '#call' do
    subject { described_class.new(fst_account_id: fst_account_id).call(module_name: module_name, data: data) }
    let(:data) { { 'key' => 'value' } }

    context 'when module name is valid' do
      let(:module_name) { :agents_mapping }

      it 'writes the data to the file' do
        expect(CloudAdapter::Storage).to receive(:store).with("#{fst_account_id}/fservice_mapping/agents.json",
          data.to_json, S3_CONFIG[:freshstatus_migration_bucket], { region: PodConfig['GLOBAL_REGION'] })
        subject
      end

      context 'when an error occurs' do
        before do
          allow(CloudAdapter::Storage).to receive(:store).and_raise(StandardError.new('Error'))
        end

        it 'raises an exception' do
          expect { subject }.to raise_error(StatusPage::Exceptions::ImportException, "Failed to write #{module_name} data with error: Error")
        end
      end
    end

    context 'when module name is invalid' do
      let(:module_name) { Faker::Lorem.word }

      it 'raises an exception' do
        expect { subject }.to raise_error(StatusPage::Exceptions::ImportException, "Failed to write #{module_name} data with error: Invalid module name")
      end
    end
  end
end
