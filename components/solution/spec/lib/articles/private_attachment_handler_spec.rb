# frozen_string_literal: true

require 'spec_helper'
require_relative '../../helpers/solution/articles_test_helper_methods'

RSpec.describe Articles::PrivateAttachmentHandler, type: :unit do
  include Solution::ArticlesTestHelperMethods

  let(:attachment_record) do
    att = Helpdesk::Attachment.create!(content_file_size: 5.megabytes)
    allow(att).to receive(:resource).and_return(double('File'))
    allow(att).to receive(:standalone?).and_return(true)
    att
  end

  let(:big_attachment) do
    att = Helpdesk::Attachment.create!(content_file_size: 50.megabytes)
    allow(att).to receive(:resource).and_return(double('File'))
    allow(att).to receive(:standalone?).and_return(true)
    att
  end

  let(:cloud_files) { [] }
  let(:attachments_proxy) { [] }
  let(:article) do
    double(
      'Article',
      current_version: double('Version', attachments: [attachment_record]),
      attachments: attachments_proxy,
      cloud_files: double('CloudFiles', map: []),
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

    it 'captures cloud_file_ids_before_update from article' do
      article_with_cloud = double('Article', cloud_files: [double(id: 10), double(id: 20)])
      handler = described_class.new(params: { article: article_with_cloud, attachments: [], cloud_attachments: [] })
      expect(handler.instance_variable_get(:@cloud_file_ids_before_update)).to eq([10, 20])
    end

    it 'handles nil article with empty cloud_file_ids_before_update' do
      handler = described_class.new(params: { article: nil, attachments: [1], cloud_attachments: [2] })
      expect(handler.instance_variable_get(:@cloud_file_ids_before_update)).to eq([])
    end
  end

  describe '#valid?' do
    it 'returns true when attachment size is within limit' do
      allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
      handler = described_class.new(params: { article: article, attachments: [attachment_record.id], cloud_attachments: cloud_files })
      expect(handler.valid?).to be true
    end

    it 'returns false when attachment size exceeds limit' do
      allow(Account.current.attachments).to receive(:where).and_return([big_attachment])
      handler = described_class.new(params: { article: article, attachments: [big_attachment.id], cloud_attachments: cloud_files })
      expect(handler.valid?).to be false
    end
  end

  describe '#call' do
    context 'when no attachments or cloud files are present' do
      it 'sets version params without processing attachments' do
        handler = described_class.new(params: { article: article, attachments: nil, cloud_attachments: nil })
        expect(article).to receive(:attachment_params=).with(hash_including(:private_attachments))
        expect(handler).not_to receive(:attachment_builder)
        handler.call
      end
    end

    context 'when attachments are present' do
      it 'associates attachments to the article' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(params: { article: article, attachments: [attachment_record.id], cloud_attachments: cloud_files })
        allow(handler).to receive(:attachment_builder)
        expect { handler.call }.to change { attachments_proxy.size }.by(1)
        expect(attachments_proxy).to include(attachment_record)
      end

      it 'calls attachment_builder with correct arguments' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(params: { article: article, attachments: [attachment_record.id], cloud_attachments: cloud_files })
        expect(handler).to receive(:attachment_builder).with(article, attachments_proxy, [])
        handler.call
      end
    end

    context 'when mee_article_clone flag is enabled' do
      before { allow_any_instance_of(Account).to receive(:mee_article_clone?).and_return(true) }

      it 'calls associate_and_duplicate_attachments' do
        allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
        handler = described_class.new(params: { article: article, attachments: [attachment_record.id], cloud_attachments: cloud_files })
        expect(handler).to receive(:associate_and_duplicate_attachments).and_call_original
        allow(handler).to receive(:attachment_builder)
        handler.call
      end
    end

    context 'when cloning article with attachments' do
      before do
        allow(User).to receive(:current).and_return(@agent)
        allow_any_instance_of(Account).to receive(:mee_article_clone?).and_return(true)
      end

      let(:original_article) { get_permanent_article }
      let(:original_attachment) { build_article_attachment(attachable: original_article) }
      let(:standalone_attachment) { build_standalone_attachment }
      let(:cloud_attachment) { build_cloud_attachment(article: original_article) }
      let(:cloned_article) { get_draft_article }

      context 'when attachment has article associated (not standalone)' do
        it 'duplicates the attachment' do
          stub_attachment_resource(original_attachment)
          allow(Account.current.attachments).to receive(:where).with(id: [original_attachment.id]).and_return([original_attachment])
          handler = described_class.new(params: {
            article: cloned_article, attachments: [original_attachment.id], cloud_attachments: []
          })
          allow(handler).to receive(:attachment_builder)
          handler.call
          expect(cloned_article.attachments.size).to eq(1)
          cloned_attachment = cloned_article.attachments.first
          expect(cloned_attachment.id).not_to eq(original_attachment.id)
          expect(cloned_article.attachment_params[:private_attachments][:attachments]).to include(cloned_attachment.id)
          expect(cloned_article.attachment_params[:private_attachments][:attachments]).not_to include(original_attachment.id)
        end
      end

      context 'when attachment has no article associated (standalone)' do
        it 'reuses existing attachment' do
          allow(Account.current.attachments).to receive(:where).with(id: [standalone_attachment.id]).and_return([standalone_attachment])
          handler = described_class.new(params: {
            article: cloned_article, attachments: [standalone_attachment.id], cloud_attachments: []
          })
          allow(handler).to receive(:attachment_builder)
          handler.call
          expect(cloned_article.attachments).to include(standalone_attachment)
          expect(cloned_article.attachment_params[:private_attachments][:attachments]).to include(standalone_attachment.id)
        end
      end

      context 'when attachment already belongs to current article' do
        it 'does not duplicate, just tracks the ID' do
          existing_attachment = build_article_attachment(attachable: cloned_article)
          allow(Account.current.attachments).to receive(:where).with(id: [existing_attachment.id]).and_return([existing_attachment])
          handler = described_class.new(params: {
            article: cloned_article, attachments: [existing_attachment.id], cloud_attachments: []
          })
          allow(handler).to receive(:attachment_builder)
          initial_attachment_count = cloned_article.attachments.count
          handler.call
          expect(cloned_article.attachments.count).to eq(initial_attachment_count)
          expect(cloned_article.attachment_params[:private_attachments][:attachments]).to include(existing_attachment.id)
        end
      end

      context 'when cloning with both associated and non-associated attachments' do
        it 'duplicates associated attachment and reuses non-associated attachment' do
          stub_attachment_resource(original_attachment)
          allow(Account.current.attachments).to receive(:where)
            .with(id: [original_attachment.id, standalone_attachment.id])
            .and_return([original_attachment, standalone_attachment])
          handler = described_class.new(params: {
            article: cloned_article,
            attachments: [original_attachment.id, standalone_attachment.id],
            cloud_attachments: []
          })
          allow(handler).to receive(:attachment_builder)
          handler.call
          expect(cloned_article.attachments.size).to eq(2)
          attachment_ids = cloned_article.attachment_params[:private_attachments][:attachments]
          expect(attachment_ids).to include(standalone_attachment.id)
          expect(attachment_ids).not_to include(original_attachment.id)
          expect(attachment_ids.size).to eq(2)
        end
      end

      context 'when cloning with cloud attachments' do
        it 'includes cloud attachments in params' do
          handler = described_class.new(params: {
            article: cloned_article, attachments: [], cloud_attachments: [cloud_attachment.id]
          })
          allow(handler).to receive(:attachment_builder)
          handler.call
          expect(cloned_article.attachment_params[:private_attachments][:cloud_attachments]).to eq([cloud_attachment.id])
        end
      end

      context 'when cloning with regular and cloud attachments' do
        it 'handles both attachment types together' do
          stub_attachment_resource(original_attachment)
          allow(Account.current.attachments).to receive(:where).with(id: [original_attachment.id]).and_return([original_attachment])
          handler = described_class.new(params: {
            article: cloned_article,
            attachments: [original_attachment.id],
            cloud_attachments: [cloud_attachment.id]
          })
          allow(handler).to receive(:attachment_builder)
          handler.call
          expect(cloned_article.attachments.size).to eq(1)
          cloned_attachment = cloned_article.attachments.first
          expect(cloned_attachment.id).not_to eq(original_attachment.id)
          expect(cloned_article.attachment_params[:private_attachments][:attachments]).to include(cloned_attachment.id)
          expect(cloned_article.attachment_params[:private_attachments][:cloud_attachments]).to eq([cloud_attachment.id])
        end
      end
    end
  end

  describe '#assign_version_params' do
    it 'sets attachment_params with private_attachments' do
      allow(Account.current.attachments).to receive(:where).and_return([attachment_record])
      handler = described_class.new(params: { article: article, attachments: [attachment_record.id], cloud_attachments: [] })
      allow(handler).to receive(:attachment_builder)
      expect(article).to receive(:attachment_params=).with(hash_including(:private_attachments))
      handler.call
    end
  end
end
