# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Scripts::FsBotService do
  let(:account) { @account }
  let(:display_id) { 123 }
  let(:devops_account) { 'test-account.freshservice.com' }
  let(:account_id) { account.id }
  let(:domain) { account.full_domain }
  let(:shard_mapping) { instance_double('ShardMapping', account_id: account_id, shard_name: 'shard1') }

  let(:base_args) do
    {
      'display_id' => display_id,
      'devops_account' => devops_account,
      'requester_id' => 'test@example.com',
      'subject' => 'Test Subject',
      'custom_fields' => {
        'account_id' => account_id.to_s,
        'confirm_account_id' => account_id.to_s,
        'account_domain' => domain
      },
      'file' => 'test_script.rb'
    }
  end

  let(:service) { described_class.new(base_args) }

  before do
    allow(AppConfig).to receive(:[]).with(:fsbot).and_return({ bucket: 'fs-bot-staging', api_key: 'test-api-key' })
    allow(PodConfig).to receive(:[]).with('GLOBAL_REGION').and_return('us-east-1')
    allow(ShardMapping).to receive(:fetch_by_domain).with(domain).and_return(shard_mapping)
    allow(ShardMapping).to receive(:fetch_by_account_id).with(account_id).and_return(shard_mapping)
    allow(Sharding).to receive(:run_on_shard).with('shard1').and_yield
    allow(Account).to receive(:fetch_by_id).with(account_id).and_return(account)
    allow(account).to receive(:make_current).and_return(account)
    allow(account).to receive(:msp?).and_return(false)
  end

  describe '#execute' do
    context 'when all validations pass' do
      let(:script_content) { 'class TestScript; def self.run_script(args); {message: "Success"}; end; end' }
      let(:script_result) { { message: 'Success' } }

      before do
        allow(CloudAdapter::Storage).to receive(:read).with('test_script.rb', 'fs-bot-staging', { region: 'us-east-1' }).and_return(script_content)
        allow(HTTParty).to receive(:post).and_return(double('response'))
        allow(HTTParty).to receive(:put).and_return(double('response'))
      end

      it 'executes the script and processes the result' do
        expect(HTTParty).to receive(:post).with(
          "https://#{devops_account}/api/v2/tickets/#{display_id}/notes",
          hash_including(
            basic_auth: { username: 'test-api-key' },
            headers: { 'Content-Type' => 'application/json' },
            body: { body: 'Success', private: false }.to_json
          )
        )
        expect(HTTParty).to receive(:put).with(
          "https://#{devops_account}/api/v2/tickets/#{display_id}",
          hash_including(
            basic_auth: { username: 'test-api-key' },
            headers: { 'Content-Type' => 'application/json' },
            body: { status: ::Ticket::TicketField::TicketStatus::CLOSED }.to_json
          )
        )
        service.execute
      end

      context 'when result includes files' do
        let(:script_content) { 'class TestScript; def self.run_script(args); {message: "Success with files", files: ["/tmp/test1.txt", "/tmp/test2.txt"]}; end; end' }
        let(:zipfile_mock) { instance_double('Zip::File') }
        let(:expected_zip_path) { Rails.root.join('tmp/Test_Subject.zip').to_path }

        before do
          allow(Zip::File).to receive(:open).and_yield(zipfile_mock)
          allow(zipfile_mock).to receive(:add)
          allow(zipfile_mock).to receive(:close)
          allow(FileUtils).to receive(:rm_f)
        end

        it 'creates zip and adds it as attachment to note' do
          file_mock1 = instance_double('File')

          expect(Zip::File).to receive(:open).with(expected_zip_path, Zip::File::CREATE)
          expect(zipfile_mock).to receive(:add).with('test1.txt', '/tmp/test1.txt') { proc { true } }
          expect(zipfile_mock).to receive(:add).with('test2.txt', '/tmp/test2.txt') { proc { true } }
          expect(zipfile_mock).to receive(:close)

          expect(File).to receive(:open).with(expected_zip_path, 'rb').and_return(file_mock1)

          expect(HTTParty).to receive(:post).with(
            "https://#{devops_account}/api/v2/tickets/#{display_id}/notes",
            hash_including(
              basic_auth: { username: 'test-api-key' },
              headers: {},
              body: { body: 'Success with files', private: false, attachments: [file_mock1] }
            )
          )

          expect(FileUtils).to receive(:rm_f).with('/tmp/test1.txt')
          expect(FileUtils).to receive(:rm_f).with('/tmp/test2.txt')
          expect(FileUtils).to receive(:rm_f).with(expected_zip_path)

          service.execute
        end
      end

      context 'when result is not a hash' do
        let(:script_content) { 'class TestScript; def self.run_script(args); "Success"; end; end' }

        it 'adds note and closes ticket' do
          expect(HTTParty).to receive(:post)
          expect(HTTParty).to receive(:put)
          service.execute
          expect(service.args).not_to include(:script_result)
        end
      end

      context 'when result is a hash' do
        let(:script_content) { 'class TestScript; def self.run_script(args); {message: "Success"}; end; end' }

        it 'should merge the result with the args' do
          service.execute
          expect(service.args).to include(script_result)
        end
      end

      context 'when automation flag is true' do
        let(:base_args) { super().merge('automation' => true) }

        it 'returns result without side effects' do
          expect(HTTParty).not_to receive(:post)
          expect(HTTParty).not_to receive(:put)

          result = service.execute
          expect(result).to eq(script_result)
        end
      end
    end

    context 'when validation fails' do
      before do
        allow(service).to receive(:validate_account_information).and_return(false)
      end

      it 'adds note and closes ticket' do
        expect(HTTParty).to receive(:post)
        expect(HTTParty).to receive(:put)

        service.execute
      end
    end

    context 'when an error occurs' do
      let(:error_message) { 'Script execution failed' }

      before do
        allow(CloudAdapter::Storage).to receive(:read).and_raise(StandardError.new(error_message))
        allow(Rails.logger).to receive(:error)
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'logs error and adds note with error message' do
        expect(Rails.logger).to receive(:error).with("FSBot error in ticket ##{display_id}: #{error_message}")
        expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
        expect(HTTParty).to receive(:post).with(
          "https://#{devops_account}/api/v2/tickets/#{display_id}/notes",
          hash_including(
            basic_auth: { username: 'test-api-key' },
            headers: { 'Content-Type' => 'application/json' },
            body: { body: "Script execution failed with error: #{error_message}", private: false }.to_json
          )
        )

        service.execute
      end

      context 'when automation flag is false' do
        let(:base_args) { super().merge('automation' => false) }

        it 'logs error and adds note with error message' do
          expect(Rails.logger).to receive(:error).with("FSBot error in ticket ##{display_id}: #{error_message}")
          expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
          expect(HTTParty).to receive(:post).with(
            "https://#{devops_account}/api/v2/tickets/#{display_id}/notes",
            hash_including(
              basic_auth: { username: 'test-api-key' },
              headers: { 'Content-Type' => 'application/json' },
              body: { body: "Script execution failed with error: #{error_message}", private: false }.to_json
            )
          )

          service.execute
        end
      end

      context 'when automation flag is true' do
        let(:base_args) { super().merge('automation' => true) }

        it 'logs error but does not add note to ticket' do
          expect(Rails.logger).to receive(:error).with("FSBot error in ticket ##{display_id}: #{error_message}")
          expect(NewRelic::Agent).to receive(:notice_error).with(instance_of(StandardError))
          expect(HTTParty).not_to receive(:post)

          service.execute
        end
      end
    end
  end

  describe '#validate_account_information' do
    context 'when all required fields are present and valid' do
      it 'returns true' do
        expect(service.send(:validate_account_information)).to be true
      end

      it 'validate_account_id should return false when shard_mapping is nil' do
        allow(ShardMapping).to receive(:fetch_by_account_id).with(account_id).and_return(nil)
        expect(service.send(:validate_account_id)).to be false
        expect(service.args[:message]).to eq("Account ID #{account_id} not found, Please check the account ID provided.")
      end

      it 'returns false when custom_fields are missing' do
        base_args.delete('custom_fields')
        expect(service.send(:validate_account_information)).to be false
        expect(service.args[:message]).to eq('Error in validating account information')
      end
    end

    context 'when account IDs do not match' do
      let(:base_args) do
        super().merge('custom_fields' => super()['custom_fields'].merge('confirm_account_id' => '999'))
      end

      it 'returns false and sets error message' do
        result = service.send(:validate_account_information)
        expect(result).to be false
        expect(service.args[:message]).to eq('Mismatch in account IDs and domain provided, Please check the account ID and domain provided.')
      end
    end

    context 'when account is MSP' do
      before do
        allow(account).to receive(:msp?).and_return(true)
      end

      it 'returns false and sets MSP error message' do
        result = service.send(:validate_account_information)
        expect(result).to be false
        expect(service.args[:message]).to eq('MSP Account is not supported yet')
      end
    end

    context 'when account_id present in custom_fields' do
      it 'returns true' do
        base_args['custom_fields'].delete('account_domain')
        result = service.send(:validate_account_information)
        expect(result).to be true
      end
    end

    context 'when account_ids present in custom_fields' do
      let(:base_args) do
        super().merge('custom_fields' => super()['custom_fields'].merge('account_ids' => account_id.to_s))
      end

      it 'returns true' do
        base_args['custom_fields'].delete('account_id')
        result = service.send(:validate_account_information)
        expect(result).to be true
      end

      it 'returns false when account_ids invalid' do
        base_args['custom_fields'].delete('account_id')
        allow(ShardMapping).to receive(:fetch_by_account_id).with(account_id).and_return(nil)
        expect(service.send(:validate_account_information)).to be false
        expect(service.args[:message]).to eq("Account ID #{account_id} not found, Please check the account ID provided.")
      end

      it 'returns false when account_ids is nil' do
        base_args['custom_fields'].delete('account_ids')
        expect(service.send(:validate_account_ids)).to be false
      end
    end

    context 'when source_account_id present in custom_fields' do
      let(:base_args) do
        super().merge('custom_fields' => super()['custom_fields'].merge('source_account_id' => account_id))
      end

      it 'returns true' do
        base_args['custom_fields'].delete('account_id')
        result = service.send(:validate_account_information)
        expect(result).to be true
      end

      it 'returns false when source_account_id invalid' do
        base_args['custom_fields'].delete('account_id')
        allow(ShardMapping).to receive(:fetch_by_account_id).with(account_id).and_return(nil)
        expect(service.send(:validate_account_information)).to be false
        expect(service.args[:message]).to eq("Account ID #{account_id} not found, Please check the account ID provided.")
      end
    end

    context 'when account_id/account_ids/source_account_id are missing' do
      it 'returns true' do
        base_args['custom_fields'].delete('account_id')
        base_args['custom_fields'].delete('account_ids')
        base_args['custom_fields'].delete('source_account_id')
        expect(service.send(:validate_account_information)).to be true
      end
    end
  end

  describe '#prepare_zip' do
    let(:base_args) do
      super().merge(
        files: ['/tmp/test1.txt', '/tmp/test2.txt'],
        subject: 'Test Subject With Spaces'
      )
    end
    let(:zipfile_mock) { instance_double('Zip::File') }

    before do
      allow(Zip::File).to receive(:open).and_yield(zipfile_mock)
      allow(zipfile_mock).to receive(:add)
      allow(zipfile_mock).to receive(:close)
    end

    it 'creates zip file and adds files' do
      expected_zip_path = Rails.root.join('tmp/Test_Subject_With_Spaces.zip').to_path

      expect(Zip::File).to receive(:open).with(expected_zip_path, Zip::File::CREATE)
      expect(zipfile_mock).to receive(:add).with('test1.txt', '/tmp/test1.txt') { proc { true } }
      expect(zipfile_mock).to receive(:add).with('test2.txt', '/tmp/test2.txt') { proc { true } }
      expect(zipfile_mock).to receive(:close)

      service.send(:prepare_zip)
      expect(service.args[:zip]).to eq([expected_zip_path])
    end
  end

  describe '#delete_files' do
    let(:base_args) do
      super().merge(
        files: ['/tmp/test1.txt', '/tmp/test2.txt'],
        zip: ['/tmp/test.zip']
      )
    end

    before do
      allow(FileUtils).to receive(:rm_f)
    end

    it 'removes all files and zip files' do
      expect(FileUtils).to receive(:rm_f).with('/tmp/test1.txt')
      expect(FileUtils).to receive(:rm_f).with('/tmp/test2.txt')
      expect(FileUtils).to receive(:rm_f).with('/tmp/test.zip')
      service.send(:delete_files)
    end
  end
end
