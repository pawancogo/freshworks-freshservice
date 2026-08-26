# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Utils::ConversationEntryBuilder do
  let(:user_name) { "Test User" }
  let(:timestamp) { "2024-06-01T10:00:00Z" }
  let(:timezone) { "Asia/Kolkata" }
  let(:formatted_time) { Time.iso8601(timestamp).in_time_zone(timezone).iso8601 }
  let(:fs_url) { "https://cdn.example.com/fresh_image.png" }
  let(:message_markdown) { "Hello *world* ! ![image](https://example.com/image.png)" }
  let(:html_message) { "<p>Hello <strong>world</strong> ! <img src=\"https://example.com/image.png\"></p>" }
  let(:multi_modal_enabled) { true }

  let(:entry) do
    {
      "user_type" => "user",
      "timestamp" => timestamp,
      "message" => message_markdown,
      "attachments" => [{"id" => "123", "file_name" => "image.png", "url" => "https://example.com/image.png"}]
    }
  end

  let(:params) do
    {
      "app_users" => [{ "profile" => { "timezone" => timezone } }]
    }
  end

  let(:fs_attachments) do
    {
      "123" => double("Attachment", canonical_url: fs_url)
    }
  end

  let(:attachments_handler_instance) do
    instance_double(ServiceBot::Utils::AttachmentsHandler,
                    fs_url_replaced_attachments: [fs_attachments["123"]],
                    fs_url_for_file_name: fs_url)
  end

  subject(:builder) { described_class.new(params: params, entry: entry, fs_attachments: fs_attachments) }

  before do
    allow(User).to receive_message_chain(:current, :name).and_return(user_name)
    allow(Account).to receive_message_chain(:current, :mee_multi_modal_support?).and_return(multi_modal_enabled)
    allow(MarkdownUtils).to receive(:markdown_to_html).with(message_markdown).and_return(html_message)
    allow(ServiceBot::Utils::AttachmentsHandler).to receive(:new).and_return(attachments_handler_instance)
  end

  describe '#build' do
    it 'returns a conversation entry with cleaned message and fresh attachments' do
      result = builder.build

      expect(result).to include(
        "name" => user_name,
        "timestamp" => formatted_time,
        "attachments" => [fs_attachments["123"]]
      )
      expect(result["message"]).to include(fs_url)
    end
  end

  context 'when user is a bot' do
    before { entry["user_type"] = "bot" }

    it 'uses "Servicebot" as the name' do
      expect(builder.build["name"]).to eq("Servicebot")
    end
  end

  context 'when multi-modal support is disabled' do
    let(:multi_modal_enabled) { false }

    it 'uses raw markdown_to_html output for message and no attachments' do
      result = builder.build
      expect(result["message"]).to eq(html_message)
      expect(result["attachments"]).to eq([])
    end
  end

  context 'when fs_url is nil for an image' do
    let(:fs_url) { nil }

    it 'does not replace the image URL in the HTML' do
      original_html = "<p>Hello <strong>world</strong> ! <img src=\"https://example.com/image.png\"></p>"
      allow(MarkdownUtils).to receive(:markdown_to_html).and_return(original_html)
      allow(attachments_handler_instance).to receive(:fs_url_for_file_name).with("image.png").and_return(nil)
      result = builder.build
      expect(result["message"]).to include("https://example.com/image.png")
      expect(result["message"]).not_to include("freshurl.com") # ensure no replacement
    end
  end
end
