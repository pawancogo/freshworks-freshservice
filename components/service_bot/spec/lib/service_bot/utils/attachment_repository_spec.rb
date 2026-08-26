# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Utils::AttachmentRepository do
  let(:file_name) { "test.txt" }
  let(:file_size) { 1024 }
  let(:original_url) { "https://example.com/test.txt?X-Amz-Date=20250617T123000Z&X-Amz-Expires=3600" }
  let(:active_url) { "https://cdn.example.com/test.txt" }

  let(:valid_attachment) { { "id" => "ATT123", "file_name" => file_name, "file_size" => file_size, "url" => original_url } }
  let(:invalid_attachment) { { "id" => "INVALID", "file_name" => nil, "url" => nil } }
  let(:params) { { channel_type: "ms_teams", channel_unique_id: "abc123", attachments: [valid_attachment, invalid_attachment] } }
  let(:builder_instance) { instance_double(ServiceBot::Utils::AttachmentObjectBuilder) }
  let(:built_attachment) { double("Attachment", save: true) }

  before do
    allow(ServiceBot::Utils::AttachmentObjectBuilder).to receive(:new).and_return(builder_instance)
    allow(builder_instance).to receive(:build).and_return(built_attachment)

    handler_instance = instance_double("ServiceBot::Utils::AttachmentUrlHandler", active_url: active_url)
    allow(ServiceBot::Utils::AttachmentUrlHandler).to receive(:new).and_return(handler_instance)
  end

  describe "#saved_attachments" do
    it "returns a hash of saved attachments for valid entries" do
      repo = described_class.new(params: params)
      result = repo.saved_attachments
      expect(result).to be_a(Hash)
      expect(result.keys).to include("ATT123")
      expect(result["ATT123"]).to eq(built_attachment)
    end

    it "skips invalid attachments" do
      repo = described_class.new(params: params)
      result = repo.saved_attachments
      expect(result.keys).not_to include("INVALID")
    end

    it "calls AttachmentUrlHandler with correct params" do
      expect(ServiceBot::Utils::AttachmentUrlHandler).to receive(:new).with(
        params: {
          channel_type: "ms_teams",
          channel_unique_id: "abc123",
          attachment: valid_attachment
        }
      ).and_call_original
      repo = described_class.new(params: params)
      repo.saved_attachments
    end

    it "calls AttachmentObjectBuilder with modified attachment" do
      expect(ServiceBot::Utils::AttachmentObjectBuilder).to receive(:new).with(
        hash_including(attachment: hash_including("url" => active_url))
      ).and_return(builder_instance)
      repo = described_class.new(params: params)
      repo.saved_attachments
    end

    it "does not include attachments if save fails" do
      allow(built_attachment).to receive(:save).and_return(false)
      repo = described_class.new(params: params)
      result = repo.saved_attachments
      expect(result).to be_empty
    end
  end

  describe "AttachmentValidator.valid?" do
    it "returns true for attachments with url and file_name" do
      expect(described_class::AttachmentValidator.valid?(valid_attachment)).to be true
    end

    it "returns false for attachments missing url or file_name" do
      expect(described_class::AttachmentValidator.valid?(invalid_attachment)).to be false
    end
  end
end
