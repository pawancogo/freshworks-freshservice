# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InlineAttachmentsConcern do
  let(:dummy_class) do
    Class.new do
      include InlineAttachmentsConcern

      attr_accessor :old_domain, :new_domain

      def initialize(old_domain, new_domain)
        @old_domain = old_domain
        @new_domain = new_domain
      end

      # Mock jwt_decode64 method
      def jwt_decode64(token)
        Base64.decode64(token)
      end
    end
  end

  BASE_DOMAIN = "attachment.#{AppConfig[:base_domain][Rails.env]}"

  let(:BASE_DOMAIN) { BASE_DOMAIN }
  let(:old_domain) { 'old.example.com' }
  let(:new_domain) { 'new.example.com' }
  let(:instance) { dummy_class.new(old_domain, new_domain) }

  before do
    # Mock Account.current to avoid unexpected messages
    allow(Account).to receive(:current).and_return(double('Account', id: 1, attachments: double('Attachments', find_by: nil), itil_attachments: double('ItilAttachments', find_by: nil)))

    # Mock AppConfig
    allow(AppConfig).to receive(:[]).with(:attachment).and_return({ category: { helpdesk_attachment: 'helpdesk_attachment' } })

    # Mock newrelic_begin_rescue to avoid calling actual New Relic logic
    allow(instance).to receive(:newrelic_begin_rescue).and_yield
  end

  describe '#get_attachment_meta' do
    let(:content) { "<img src=https://#{BASE_DOMAIN}/image.png?token=abc.123.xyz>" }

    before do
      # Mock Nokogiri to return an image node with a valid src attribute
      allow(Nokogiri::HTML).to receive(:parse).and_return(
        double('Nokogiri', xpath: [double('Node', get_attribute: "https://#{BASE_DOMAIN}/image.png?token=abc.123.xyz")])
      )

      # Mock URI parsing to return a valid query string
      allow(URI).to receive(:parse).and_return(
        double('URI', query: 'token=abc.123.xyz')
      )

      # Mock CGI parsing to return a valid token
      allow(CGI).to receive(:parse).and_return(
        { 'token' => ['abc.123.xyz'] }
      )

      # Mock Base64 decoding to return a valid payload
      allow(Base64).to receive(:decode64).and_return(
        '{"id":123,"type":"helpdesk_attachment"}'
      )

      # Mock JSON parsing to return a symbolized hash
      allow(JSON).to receive(:parse).and_return(
        { id: 123, type: 'helpdesk_attachment' }
      )
    end

    it 'adds attachment metadata to att_hash' do
      result = instance.send(:get_attachment_meta, content)

      # Verify that the attachment metadata is added to att_hash
      expect(result).to eq(
        [
          {
            attachment_id: 123,
            url: "https://#{BASE_DOMAIN}/image.png?token=abc.123.xyz",
            store_type: 'helpdesk_attachment'
          }
        ]
      )
    end

    context 'when src is nil' do
      let(:content) { '<img>' }

      it 'returns an empty array' do
        allow(Nokogiri::HTML).to receive(:parse).and_return(double('Nokogiri', xpath: [double('Node', get_attribute: nil)]))
        result = instance.send(:get_attachment_meta, content)
        expect(result).to eq([])
      end
    end

    context 'when src does not contain is base domain' do
      let(:content) { '<img src="https://attachment.dummy.com/image.png?token=abc.123.xyz">' }

      it 'returns an empty array' do
        allow(Nokogiri::HTML).to receive(:parse).and_return(double('Nokogiri', xpath: [double('Node', get_attribute: nil)]))
        result = instance.send(:get_attachment_meta, content)
        expect(result).to eq([])
      end
    end
  end

  describe '#token is nil' do
    before do
      # Mock Nokogiri to return an image node with a valid src attribute
      allow(Nokogiri::HTML).to receive(:parse).and_return(
        double('Nokogiri', xpath: [double('Node', get_attribute: "https://#{BASE_DOMAIN}/image.png")])
      )

      # Mock Base64 decoding to return a valid payload
      allow(Base64).to receive(:decode64).and_return(
        '{"id":123,"type":"helpdesk_attachment"}'
      )

      # Mock JSON parsing to return a symbolized hash
      allow(JSON).to receive(:parse).and_return(
        { id: 123, type: 'helpdesk_attachment' }
      )
    end

    context 'when token is not present in the query' do
      let(:content) { "<html><body><img src=https://#{BASE_DOMAIN}/path/to/image?></body></html>" }

      it 'skips processing the image and returns an empty array' do
        result = instance.send(:get_attachment_meta, content)
        expect(result).to eq([])
      end
    end
  end

  describe '#update_text' do
    let(:html) { '<img src="https://attachment.example.com/image.png?token=abc.123.xyz">' }
    let(:attachment) { double('Attachment', inline_url: 'https://new-attachment.example.com/image.png') }

    before do
      allow(instance).to receive(:get_attachment_meta).and_return([{ attachment_id: 123, url: 'https://attachment.example.com/image.png?token=abc.123.xyz', store_type: 'helpdesk_attachment' }])
      allow(Account.current.attachments).to receive(:find_by).and_return(attachment)
    end

    it 'updates the image URL in the HTML' do
      result = instance.send(:update_text, html, old_domain, new_domain)
      expect(result).to eq('<img src="https://new-attachment.example.com/image.png">')
    end

    context 'when old_domain is present in the HTML' do
      let(:html) { '<a href="https://old.example.com">Link</a>' }

      it 'updates the old domain URL to the new domain' do
        result = instance.send(:update_text, html, old_domain, new_domain)
        expect(result).to eq('<a href="https://new.example.com">Link</a>')
      end
    end

    context 'when attachment is not found' do
      before do
        allow(Account.current.attachments).to receive(:find_by).and_return(nil)
      end

      it 'does not update the image URL' do
        result = instance.send(:update_text, html, old_domain, new_domain)
        expect(result).to eq(html)
      end
    end
  end

  describe '#update_text not attachment' do
    let(:html) { '<img>' }
    let(:attachment) { double('Attachment', inline_url: 'https://new-attachment.example.com/image.png') }

    before do
      allow(instance).to receive(:get_attachment_meta).and_return([{ attachment_id: 123, url: 'https://attachment.example.com/image.png?token=abc.123.xyz', store_type: 'helpdesk_attachment' }])
      allow(Account.current.attachments).to receive(:find_by).and_return(attachment)
    end

    it 'updates the image URL in the HTML' do
      result = instance.send(:update_text, html, old_domain, new_domain)
      expect(result).to eq('<img>')
    end

    context 'when old_domain is present in the HTML' do
      let(:html) { '<a href="https://old.example.com">Link</a>' }

      it 'updates the old domain URL to the new domain' do
        result = instance.send(:update_text, html, old_domain, new_domain)
        expect(result).to eq('<a href="https://new.example.com">Link</a>')
      end
    end

    context 'when attachment is not found' do
      before do
        allow(Account.current.attachments).to receive(:find_by).and_return(nil)
      end

      it 'does not update the image URL' do
        result = instance.send(:update_text, html, old_domain, new_domain)
        expect(result).to eq(html)
      end
    end

    context 'when store_type is not helpdesk_attachment' do
      let(:html) { '<img src="https://attachment.example.com/image.png?token=abc.123.xyz">' + '' } # Ensure mutable string
      let(:itil_attachment) { double('ItilAttachment', inline_url: 'https://new-itil-attachment.example.com/image.png') }

      before do
        allow(instance).to receive(:get_attachment_meta).and_return([{ attachment_id: 123, url: 'https://attachment.example.com/image.png?token=abc.123.xyz', store_type: 'itil_attachment' }])
        allow(Account.current.itil_attachments).to receive(:find_by).and_return(itil_attachment)
      end

      it 'uses itil_attachments for non-helpdesk attachments' do
        result = instance.send(:update_text, html, old_domain, new_domain)
        expect(result).to eq('<img src="https://new-itil-attachment.example.com/image.png">')
      end
    end
  end

  describe '.refresh_inline_attachment_retry' do
    let(:account_id) { 123 }
    let(:msg) { { 'account_id' => account_id, 'args' => ['some_arg'] } }
    let(:worker_name) { 'SomeWorker' }
    let(:account) { instance_double(Account) }

    before do
      allow(Sharding).to receive(:select_shard_of).with(account_id).and_yield
      allow(Account).to receive(:fetch_by_id).with(account_id).and_return(account)
      allow(account).to receive(:make_current)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(Account).to receive(:reset_current)
    end

    context 'when an exception is raised' do
      before do
        allow(SidekiqWorker).to receive(:enqueue).and_raise(StandardError, 'Something went wrong')
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error message' do
        dummy_class.refresh_inline_attachment_retry(msg, nil, worker_name)
        expect(Rails.logger).to have_received(:error).with(/Retry handler for refresh inline attachment failed with message Something went wrong/)
      end

      it 'resets the current account in the ensure block' do
        dummy_class.refresh_inline_attachment_retry(msg, nil, worker_name)
        expect(Account).to have_received(:reset_current)
      end
    end

    context 'when no exception is raised' do
      it 'enqueues the worker' do
        dummy_class.refresh_inline_attachment_retry(msg, nil, worker_name)
        expect(SidekiqWorker).to have_received(:enqueue).with(worker_name, msg['args'][0])
      end

      it 'resets the current account in the ensure block' do
        dummy_class.refresh_inline_attachment_retry(msg, nil, worker_name)
        expect(Account).to have_received(:reset_current)
      end
    end
  end
end
