# frozen_string_literal: true

require 'spec_helper'
require_relative '../../helpers/solution/articles_test_helper_methods'

RSpec.describe Articles::PublicAttachmentHandler, type: :unit do
  include Solution::ArticlesTestHelperMethods

  let(:attachment_stub) { double('Attachment', size: 5.megabytes) }
  let(:big_attachment_stub) { double('Attachment', size: 50.megabytes) }
  let(:cloud_files) { [] }
  let(:attachments_proxy) { [] }
  let(:article) do
    double(
      'Article',
      current_version: double('Version', attachments: [double(content_file_size: 2.megabytes)]),
      attachments: attachments_proxy,
      'attachment_params=': nil
    )
  end

  describe '#initialize' do
    it 'sets instance variables correctly' do
      handler = described_class.new(params: { article: article, attachments: [1], cloud_attachments: [2] })
      expect(handler.instance_variable_get(:@article)).to eq(article)
      expect(handler.instance_variable_get(:@attachments)).to eq([1])
      expect(handler.instance_variable_get(:@cloud_files)).to eq([2])
    end

    it 'captures attachment_ids_before_update from article' do
      article_with_attachments = double('Article', attachments: [double(id: 10), double(id: 20)])
      handler = described_class.new(params: { article: article_with_attachments, attachments: [], cloud_attachments: [] })
      expect(handler.instance_variable_get(:@attachment_ids_before_update)).to eq([10, 20])
    end

    it 'handles nil article with empty attachment_ids_before_update' do
      handler = described_class.new(params: { article: nil, attachments: [1], cloud_attachments: [2] })
      expect(handler.instance_variable_get(:@attachment_ids_before_update)).to eq([])
    end
  end

  describe '#valid?' do
    it 'returns true when combined attachment size is within limit' do
      handler = described_class.new(params: { article: article, attachments: [attachment_stub], cloud_attachments: cloud_files })
      expect(handler.valid?).to be true
    end

    it 'returns false when combined attachment size exceeds limit' do
      handler = described_class.new(params: { article: article, attachments: [big_attachment_stub], cloud_attachments: cloud_files })
      expect(handler.valid?).to be false
    end

    it 'considers current version attachments in size calculation' do
      large_article = double(
        'Article',
        current_version: double('Version', attachments: [double(content_file_size: 40.megabytes)]),
        attachments: []
      )
      handler = described_class.new(params: { article: large_article, attachments: [attachment_stub], cloud_attachments: [] })
      expect(handler.valid?).to be false
    end

    it 'handles nil article gracefully' do
      handler = described_class.new(params: { article: nil, attachments: [attachment_stub], cloud_attachments: [] })
      expect(handler.valid?).to be true
    end

    it 'handles nil current_version gracefully' do
      article_without_version = double('Article', current_version: nil, attachments: [])
      handler = described_class.new(params: { article: article_without_version, attachments: [attachment_stub], cloud_attachments: [] })
      expect(handler.valid?).to be true
    end

    it 'handles nil attachments in current_version gracefully' do
      article_with_nil_attachments = double('Article', current_version: double('Version', attachments: nil), attachments: [])
      handler = described_class.new(params: { article: article_with_nil_attachments, attachments: [attachment_stub], cloud_attachments: [] })
      expect(handler.valid?).to be true
    end
  end

  describe '#call' do
    it 'sets attachment_params with public_attachments when attachments present' do
      handler = described_class.new(params: { article: article, attachments: [attachment_stub], cloud_attachments: [] })
      allow(handler).to receive(:build_normal_attachments)
      expect(article).to receive(:attachment_params=).with(hash_including(:public_attachments))
      handler.call
    end

    it 'returns early when attachment_params_present? is false' do
      handler = described_class.new(params: { article: article, attachments: nil, cloud_attachments: nil })
      expect(handler).not_to receive(:build_normal_attachments)
      expect(article).to receive(:attachment_params=).with(hash_including(:public_attachments))
      handler.call
    end
  end

end
