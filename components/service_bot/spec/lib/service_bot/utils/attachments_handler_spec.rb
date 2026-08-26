# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Utils::AttachmentsHandler do
  let(:fs_attachment_id) { "ATT001" }
  let(:canonical_url) { "https://cdn.freshservice.com/attachments/#{fs_attachment_id}" }

  let(:fs_attachment_object) do
    double("Attachment", canonical_url: canonical_url)
  end

  let(:fs_attachments) do
    { fs_attachment_id => fs_attachment_object }
  end

  let(:message_attachments) do
    [
      {
        "id" => fs_attachment_id,
        "file_name" => "report.pdf",
        "url" => "https://slack-files.com/files-pub/temp/report.pdf",
        "file_size" => 123456
      },
      {
        "id" => "UNKNOWN_ID",
        "file_name" => "image.png",
        "url" => "https://slack-files.com/files-pub/temp/image.png",
        "file_size" => 654321
      }
    ]
  end

  subject(:handler) do
    described_class.new(fs_attachments: fs_attachments, attachments_per_message: message_attachments)
  end

  describe '#fs_url_replaced_attachments' do
    it 'replaces URL with canonical_url if available' do
      result = handler.fs_url_replaced_attachments

      expect(result.length).to eq(2)

      expect(result[0]).to include(
        "id" => fs_attachment_id,
        "file_name" => "report.pdf",
        "url" => canonical_url,
        "file_size" => 123456
      )

      expect(result[1]).to include(
        "id" => "UNKNOWN_ID",
        "file_name" => "image.png",
        "url" => "https://slack-files.com/files-pub/temp/image.png",
        "file_size" => 654321
      )
    end
  end

  describe '#fs_url_for_file_name' do
    it 'returns canonical_url for matching file name' do
      expect(handler.fs_url_for_file_name("report.pdf")).to eq(canonical_url)
    end

    it 'returns nil if file name not found' do
      expect(handler.fs_url_for_file_name("nonexistent.docx")).to be_nil
    end

    it 'returns nil if canonical_url is not available for matched file name' do
      expect(handler.fs_url_for_file_name("image.png")).to be_nil
    end
  end
end
