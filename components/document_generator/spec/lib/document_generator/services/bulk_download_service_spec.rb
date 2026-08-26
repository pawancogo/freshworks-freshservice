# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../document_generator_helper'

RSpec.describe DocumentGenerator::Services::BulkDownloadService, type: :unit do
  include DocumentGeneratorHelper

  let(:document_ids) { Array.new(2) { Faker::Number.number(digits: 5) } }
  let(:job_id) { Faker::Alphanumeric.alphanumeric(number: 24) }
  let(:account_id) { Faker::Number.number(digits: 5) }
  let(:account_host) { Faker::Internet.domain_name }
  let(:account) { double('Account', id: account_id, host: account_host) }
  let(:user) { double('User') }
  let(:presigned_url) { Faker::Internet.url(scheme: 'https', path: '/documents/archive.zip') }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
    stub_const('DocumentGenerator::Services::BulkDownloadService::TEMP_DIR_PREFIX', 'document_bulk_download')
  end

  describe '#call' do
    context 'success path' do
      let(:doc_id) { document_ids.first }
      let(:documents) do
        doc = double('Document', id: doc_id, direct_attachment: nil)
        [doc]
      end
      let(:scope) { double('scope') }

      before do
        allow(account).to receive(:catalog_requested_documents).and_return(scope)
        allow(scope).to receive(:permissible).and_return(scope)
        allow(scope).to receive(:includes).with(:direct_attachment).and_return(scope)
        allow(scope).to receive(:where).with(id: document_ids).and_return(documents)
        allow(Rails.logger).to receive(:info)
        allow(CloudAdapter::Storage).to receive(:get_object).and_return(double('S3Object', upload_file: true, get: nil))
        allow(CloudAdapter::Storage).to receive(:url_for).and_return(presigned_url)
        allow(DataExportMailer).to receive_message_chain(:document_bulk_download_success, :deliver_custom)
      end

      it 'loads documents, creates zip, uploads to S3, sends success email and returns Result.success' do
        result = described_class.call(document_ids: document_ids, job_id: job_id)

        expect(result).to be_success
        expect(DataExportMailer).to have_received(:document_bulk_download_success).with(
          user: user,
          domain: account_host,
          url: presigned_url,
          document_count: 1
        )
        expect(CloudAdapter::Storage).to have_received(:url_for).with(
          anything,
          anything,
          hash_including(expires_in: 7.days.to_i, secure: true)
        )
      end

      it 'logs start and completion' do
        described_class.call(document_ids: document_ids, job_id: job_id)

        expect(Rails.logger).to have_received(:info).with(/\[DocumentBulkDownloadService\] started/)
        expect(Rails.logger).to have_received(:info).with(/\[DocumentBulkDownloadService\] completed/)
      end
    end

    context 'success path with document that has attachment and content' do
      let(:s3_chunk_object) do
        double('S3Object').tap do |obj|
          allow(obj).to receive(:get) do |&block|
            block.call('pdf-content-chunk') if block
          end
        end
      end
      let(:s3_upload_object) { double('S3Object', upload_file: true) }
      let(:attachment_id) { Faker::Number.number(digits: 3) }
      let(:attachment_path) { "path/to/#{Faker::Lorem.word}.pdf" }
      let(:attachment) { double('Attachment', id: attachment_id, content: double('Content', path: attachment_path)) }
      let(:doc_with_attachment) { double('Document', id: document_ids.first, direct_attachment: attachment) }
      let(:documents) { [doc_with_attachment] }
      let(:scope) { double('scope') }

      before do
        allow(account).to receive(:catalog_requested_documents).and_return(scope)
        allow(scope).to receive(:permissible).and_return(scope)
        allow(scope).to receive(:includes).with(:direct_attachment).and_return(scope)
        allow(scope).to receive(:where).with(id: document_ids).and_return(documents)
        allow(Rails.logger).to receive(:info)
        allow(CloudAdapter::Storage).to receive(:get_object).and_return(s3_chunk_object, s3_upload_object)
        allow(CloudAdapter::Storage).to receive(:url_for).and_return(presigned_url)
        allow(DataExportMailer).to receive_message_chain(:document_bulk_download_success, :deliver_custom)
      end

      it 'adds document to zip via write_deflated_file and s3_object.get, then uploads and sends success email' do
        result = described_class.call(document_ids: document_ids, job_id: job_id)

        expect(result).to be_success
        expect(CloudAdapter::Storage).to have_received(:get_object).with(attachment_path, anything)
        expect(s3_chunk_object).to have_received(:get)
        expect(DataExportMailer).to have_received(:document_bulk_download_success).with(
          user: user,
          domain: account_host,
          url: presigned_url,
          document_count: 1
        )
      end
    end

    context 'when StandardError is raised' do
      let(:error_message) { Faker::Lorem.sentence }

      before do
        allow(account).to receive(:catalog_requested_documents).and_return(double(permissible: double(includes: double(where: []))))
        allow(Rails.logger).to receive(:info)
        allow(Dir).to receive(:mktmpdir).and_raise(StandardError.new(error_message))
        allow(Rails.logger).to receive(:warn)
        allow(DataExportMailer).to receive_message_chain(:document_bulk_download_failure, :deliver_custom)
        allow(Result::ErrorHandler).to receive(:call)
      end

      it 'calls send_failure_email and ErrorHandler' do
        described_class.call(document_ids: document_ids, job_id: job_id)

        expect(DataExportMailer).to have_received(:document_bulk_download_failure).with(user: user, domain: account_host)
        expect(Rails.logger).to have_received(:warn).with(/\[DocumentBulkDownloadService\] Failed: #{Regexp.escape(error_message)}/)
        expect(Result::ErrorHandler).to have_received(:call).with(instance_of(StandardError))
      end
    end
  end

  describe 'add_document_to_zip' do
    let(:zip) { double('Zip') }
    let(:service) { described_class.new(document_ids: document_ids, job_id: job_id) }

    context 'when document has no direct_attachment' do
      it 'returns without adding to zip' do
        doc = double('Document', id: Faker::Number.number(digits: 4), direct_attachment: nil)

        expect { service.send(:add_document_to_zip, zip, doc) }.not_to raise_error
        expect(zip).not_to receive(:write_deflated_file)
      end
    end

    context 'when attachment has no content' do
      it 'returns without adding to zip' do
        attachment = double('Attachment', id: Faker::Number.number(digits: 3), content: nil)
        doc = double('Document', id: Faker::Number.number(digits: 4), direct_attachment: attachment)

        expect { service.send(:add_document_to_zip, zip, doc) }.not_to raise_error
      end
    end

    context 'when add_document_to_zip raises' do
      let(:att_id) { Faker::Number.number(digits: 3) }
      let(:att_path) { "path/to/#{Faker::Lorem.word}.pdf" }
      let(:documents) do
        attachment = double('Attachment', id: att_id, content: double('Content', path: att_path))
        doc = double('Document', id: document_ids.first, direct_attachment: attachment)
        [doc]
      end
      let(:scope) { double('scope') }

      before do
        allow(account).to receive(:catalog_requested_documents).and_return(scope)
        allow(scope).to receive(:permissible).and_return(scope)
        allow(scope).to receive(:includes).with(:direct_attachment).and_return(scope)
        allow(scope).to receive(:where).with(id: document_ids).and_return(documents)
        allow(Rails.logger).to receive(:info)
        allow(Rails.logger).to receive(:warn)
        allow(CloudAdapter::Storage).to receive(:get_object).and_raise(StandardError.new(Faker::Lorem.sentence))
        allow(DataExportMailer).to receive_message_chain(:document_bulk_download_failure, :deliver_custom)
        allow(Result::ErrorHandler).to receive(:call)
      end

      it 'logs warning and re-raises, then handle_error sends failure email' do
        described_class.call(document_ids: document_ids, job_id: job_id)

        expect(Rails.logger).to have_received(:warn).with(/Failed to add document_id=\d+/)
        expect(DataExportMailer).to have_received(:document_bulk_download_failure).with(user: user, domain: account_host)
        expect(Result::ErrorHandler).to have_received(:call)
      end
    end
  end

  describe 'unique_filename' do
    let(:service) { described_class.new(document_ids: document_ids, job_id: job_id) }

    it 'truncates base to 230 chars and appends attachment id and extension' do
      att_id = Faker::Number.number(digits: 2)
      base_name = Faker::Lorem.word
      attachment = double('Attachment', id: att_id, content: double('Content', path: "folder/#{base_name}.pdf"))

      filename = service.send(:unique_filename, attachment)

      expect(filename).to eq("#{base_name}_#{att_id}.pdf")
    end

    it 'sanitizes invalid filename characters' do
      att_id = Faker::Number.number(digits: 2)
      attachment = double('Attachment', id: att_id, content: double('Content', path: 'path/file?name<bad>.pdf'))

      filename = service.send(:unique_filename, attachment)

      expect(filename).not_to include('?', '<', '>')
      expect(filename).to include("_#{att_id}.pdf")
    end

    it 'truncates base to 230 chars when path base is longer than 230' do
      long_base = 'a' * 300
      att_id = Faker::Number.number(digits: 2)
      attachment = double('Attachment', id: att_id, content: double('Content', path: "folder/#{long_base}.pdf"))

      filename = service.send(:unique_filename, attachment)

      expected_base = long_base[0...230].gsub(%r{[/\\?*:<>|"]}, '_')
      expect(filename).to eq("#{expected_base}_#{att_id}.pdf")
      expect(filename.length).to eq(230 + "_#{att_id}".length + 4)
    end
  end

  describe 'sanitize_filename' do
    let(:service) { described_class.new(document_ids: document_ids, job_id: job_id) }

    it 'replaces / \\ ? * : < > | " with underscore' do
      expect(service.send(:sanitize_filename, 'a/b\\c?d*e:f<g>h|i"j')).to eq('a_b_c_d_e_f_g_h_i_j')
    end
  end

  describe 'upload_to_s3' do
    let(:service) { described_class.new(document_ids: document_ids, job_id: job_id) }

    before do
      allow(CloudAdapter::Storage).to receive(:get_object).and_return(double('S3Object', upload_file: true))
      allow(Time).to receive(:zone).and_return(ActiveSupport::TimeZone['UTC'])
      allow(Time.zone).to receive(:now).and_return(Time.utc(2025, 2, 18, 12, 0))
    end

    it 'builds s3_path with env, account id, job_id and timestamp' do
      Dir.mktmpdir do |dir|
        zip_path = File.join(dir, 'archive.zip')
        File.write(zip_path, 'fake zip content')
        s3_path = service.send(:upload_to_s3, zip_path)

        expect(s3_path).to match(%r{data/helpdesk/document_bulk_downloads/.+/#{account_id}/#{job_id}/Documents-.+\.zip})
      end
    end
  end

  describe 'send_failure_email' do
    let(:service) { described_class.new(document_ids: document_ids, job_id: job_id) }
    let(:failure_message) { Faker::Lorem.sentence }

    before do
      allow(DataExportMailer).to receive_message_chain(:document_bulk_download_failure, :deliver_custom)
      allow(Rails.logger).to receive(:warn)
    end

    it 'sends failure mail and returns Result.failure' do
      result = service.send(:send_failure_email, failure_message)

      expect(DataExportMailer).to have_received(:document_bulk_download_failure).with(user: user, domain: account_host)
      expect(Rails.logger).to have_received(:warn).with(/\[DocumentBulkDownloadService\] Failed: #{Regexp.escape(failure_message)}/)
      expect(result).to be_failure
    end
  end
end
