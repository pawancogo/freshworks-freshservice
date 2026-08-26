# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Utils::AttachmentObjectBuilder do
  let(:attachment_url) { 'https://example.com/sample.txt' }
  let(:file_content) { 'Sample file content' }
  let(:encoded_base64) { Base64.strict_encode64(file_content) }
  let(:file_name) { 'sample.txt' }
  let(:attachment_hash) { { 'file_name' => file_name, 'file_size' => file_content.bytesize, 'url' => attachment_url } }
  let(:builder) { described_class.new(attachment: attachment_hash) }
  let(:mock_attachment) { double('Attachment', content: "data:text/plain;base64,#{encoded_base64}", content_file_name: file_name, content_content_type: 'text/plain', content_file_size: file_content.bytesize) }

  before do
    allow(URI).to receive_message_chain(:parse, :open, :read).and_return(file_content)
    allow(MIME::Types).to receive(:type_for).with(file_name).and_return([MIME::Type.new('text/plain')])
    allow(MIME::Types).to receive(:type_for).with(attachment_url).and_return([MIME::Type.new('text/plain')])
    allow(Account).to receive_message_chain(:current, :attachments, :standalone, :build).and_return(mock_attachment)
  end

  describe '#build' do
    context 'when URL is valid and content is retrievable' do
      it 'returns a built attachment object with encoded data' do
        attachment = builder.build

        expect(attachment).to be_present
        expect(attachment.content).to eq("data:text/plain;base64,#{encoded_base64}")
        expect(attachment.content_file_name).to eq(file_name)
        expect(attachment.content_content_type).to eq('text/plain')
        expect(attachment.content_file_size).to eq(file_content.bytesize)
      end
    end

    context 'when an error occurs while reading the URL' do
      before do
        allow(URI).to receive_message_chain(:parse, :open).and_raise(OpenURI::HTTPError.new('Not Found', nil))
      end

      it 'logs a warning and returns nil' do
        expect(Rails.logger).to receive(:warn).with(/Failed to encode attachment from URL/)
        expect(builder.build).to be_nil
      end
    end

    context 'when MIME type is missing' do
      before do
        allow(MIME::Types).to receive(:type_for).and_return([])
      end

      it 'still builds the attachment with empty mime type' do
        attachment = builder.build
        expect(attachment.content).to start_with("data:text/plain;base64,")
      end
    end
  end
end
