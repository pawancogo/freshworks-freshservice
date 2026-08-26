# frozen_string_literal: true

require_relative '../../../../spec_helper'

module MajorIncident
  module PostIncidentReport
    module Template
      RSpec.describe TransformService, type: :service do
        include AttachmentHelper

        subject { described_class.new(args) }

        let(:attachment) { Account.current.attachments.create(description: Faker::Lorem.characters(number: 10)) }
        let(:args) { { attachment: { id: attachment.id, channel_name: Faker::Lorem.word, ti: SecureRandom.uuid }, workspace_id: Workspace.current.id } }
        let(:template) { FactoryBot.create(:post_incident_report_template, account_id: Account.current.id, state: :active) }

        describe '#call' do
          context 'when the response is successful' do
            let(:hashed_account_prefix) { "#{Digest::SHA256.hexdigest(Account.current.id.to_s)}/" }

            it 'sends the output file path via RTS' do
              allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new({success: true}.to_json, 200))
              output_s3_file_path = "#{hashed_account_prefix}#{args[:workspace_id]}/pir_template/#{args[:attachment][:id]}/output.html"
              sender_instance = instance_double('Rts::Sender', call: true)
              expect(Rts::Sender).to receive(:new).with(
                context: {
                  channel_name: args[:attachment][:channel_name],
                  ti: args[:attachment][:ti],
                  context_type: args[:context_type]
                },
                message: { status: :ok, success: true, message: output_s3_file_path }
              ).and_return(sender_instance)
              subject.call
            end
          end

          context 'when the response is fails' do
            let(:hashed_account_prefix) { "#{Digest::SHA256.hexdigest(Account.current.id.to_s)}/" }

            it 'sends the error via RTS' do
              allow(CloudAdapter::Lambda).to receive(:invoke).and_return(MockLambdaResponse.new({success: false, errors: 'page_count_exceeded'}.to_json, 400))
              sender_instance = instance_double('Rts::Sender', call: true)
              expect(Rts::Sender).to receive(:new).with(
                context: {
                  channel_name: args[:attachment][:channel_name],
                  ti: args[:attachment][:ti],
                  context_type: args[:context_type]
                },
                message: { status: :bad_request, success: false, message: :page_count_exceeded }
              ).and_return(sender_instance)
              subject.call
            end
          end
        end

        describe '#input_s3_file' do
          it 'fetches the attachment by ID' do
            expect(subject.send(:input_s3_file)).to eq(attachment)
          end
        end

        describe '#input_s3_file_path' do
          it 'returns the input S3 file path' do
            expect(subject.send(:input_s3_file_path)).to eq(attachment.content.path)
          end
        end

        describe '#output_s3_file_path' do
          it 'returns the output S3 file path' do
            allow(::Ticket::PostIncidentReport::Constants).to receive(:post_incident_report_template_path).and_return('template/path/')
            expect(subject.send(:output_s3_file_path)).to eq('template/path/output.html')
          end
        end

        describe '#template_path' do
          it 'returns the template path' do
            allow(::Ticket::PostIncidentReport::Constants).to receive(:post_incident_report_template_path).and_return('template/path/')
            expect(subject.send(:template_path)).to eq('template/path/')
          end
        end

        describe '#s3_bucket_name' do
          it 'returns the S3 bucket name' do
            expect(subject.send(:s3_bucket_name)).to eq('fs-attachment-test')
          end
        end

        describe '#convert_to_format' do
          it 'returns the expected conversion format' do
            expect(subject.send(:convert_to_format)).to eq('html')
          end
        end

        describe '#convert_from_format' do
          it 'returns the expected conversion format' do
            expect(subject.send(:convert_from_format)).to eq('docx')
          end
        end

        describe '#post_incident_report_template_path' do
          let(:hashed_account_prefix) { "#{Digest::SHA256.hexdigest(Account.current.id.to_s)}/" }

          it 'returns the correct template input path' do
            expected_path = "#{hashed_account_prefix}#{Workspace.current.id}/pir_template/#{template.id}/"
            actual_path = ::Ticket::PostIncidentReport::Constants.post_incident_report_template_path(account_id: Account.current.id, template_id: template.id, workspace_id: Workspace.current.id)
            expect(actual_path).to eq(expected_path)
          end
        end

        describe '#delete_generated_files' do
          context 'when attachment exists' do
            it 'destroys the input file' do
              expect(subject.send(:delete_generated_files)).to eq(attachment.destroy)
            end
          end

          context 'when attachment is not found' do
            it 'raises ActiveRecord::RecordNotFound' do
              allow(current_account.attachments).to receive(:find_by).and_return(nil)
              expect { subject.send(:delete_generated_files) }.to raise_error(nil)
            end
          end
        end

        class MockLambdaResponse
          attr_reader :status_code
          def initialize(file_content, status_code)
            @file_bytes = file_content
            @status_code = status_code
          end
          def payload
            Payload.new(@file_bytes)
          end
          class Payload
            def initialize(file_content)
              @file_bytes = file_content
            end
            def string
              { fileBytes: @file_bytes }.to_json
            end
          end
        end
      end
    end
  end
end
