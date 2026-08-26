# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Utils::CleanedMessage do
  describe '#build' do
    subject { described_class.new(text: text).build }

    let(:markdown_html) { "<p>Hello <strong>world</strong></p>" }

    before do
      allow(MarkdownUtils).to receive(:markdown_to_html).and_return(markdown_html)
    end

    context 'when the message has a Slack archive link' do
      let(:text) do
        "[https://example.slack.com/archives/ABC123](https://example.slack.com/archives/ABC123) Hello *world*"
      end

      it 'removes the Slack archive link and converts to HTML' do
        expect(subject).to eq(markdown_html)
      end
    end

    context 'when the message has an inline image tag without style' do
      let(:text) { "Some content ![image](https://example.com/image.png)" }
      let(:img_tag) { '<img src="https://example.com/image.png">' }
      let(:html_with_img) { "Some content #{img_tag} more text" }

      before do
        allow(MarkdownUtils).to receive(:markdown_to_html).and_return(html_with_img)
      end

      it 'adds styling and <br> tags to img tag' do
        expected = 'Some content <br><img src="https://example.com/image.png" style="max-width: 300px; height: auto; border-radius: 4px;"><br> more text'
        expect(subject).to eq(expected)
      end
    end

    context 'when input is nil' do
      let(:text) { nil }

      it 'returns converted and styled empty string' do
        expect(subject).to eq(markdown_html)
      end
    end
  end
end
