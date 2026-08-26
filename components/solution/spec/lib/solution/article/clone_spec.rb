# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../helpers/solution/articles_test_helper_methods'

RSpec.describe Solution::Article::Clone, type: :unit do
  include SolutionsHelper
  include Solution::ArticlesTestHelperMethods

  before do
    @account = Account.current
    @agent = add_test_agent(@account)
    @agent.make_current
  end

  describe '#call' do
    let(:source_folder) { get_folder }
    let(:destination_folder) { get_folder }
    let(:source_article) do
      article = get_permanent_article
      article.folder = source_folder
      article.thumbs_up = 10
      article.thumbs_down = 5
      article.hits = 100
      article.inserted_into_tickets = 3
      article.save
      article
    end

    subject(:cloner) do
      described_class.new(
        article: source_article,
        destination_folder_id: destination_folder.id
      )
    end

    context 'when cloning is successful' do
      it 'creates and returns a persisted cloned article' do
        source_article
        cloned = nil
        expect { cloned = cloner.call }.to change { Solution::Article.count }.by(1)
        expect(cloned).to be_a(Solution::Article)
        expect(cloned).to be_persisted
      end

      it 'sets correct attributes on cloned article' do
        cloned = cloner.call
        expect(cloned.title).to eq("Copy of #{source_article.title}")
        expect(cloned.folder_id).to eq(destination_folder.id)
        expect(cloned.workspace_id).to eq(destination_folder.workspace_id)
        expect(cloned.status).to eq(Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft])
        expect(cloned.user_id).to eq(@agent.id)
        expect(cloned.modified_by).to eq(@agent.id)
        expect(cloned.description).to eq(source_article.description)
      end

      it 'resets statistics and metadata to default values' do
        cloned = cloner.call
        expect(cloned.thumbs_up).to eq(0)
        expect(cloned.thumbs_down).to eq(0)
        expect(cloned.hits).to eq(0)
        expect(cloned.inserted_into_tickets).to eq(0)
        expect(cloned.approval_status).to be_nil
        expect(cloned.import_id).to be_nil
        expect(cloned.outdated).to be_falsey
        expect(cloned.review_date).to be_nil
      end

      it 'truncates title to 240 characters to fit database limit' do
        long_title = 'A' * 300
        source_article.update(title: long_title)
        cloned = cloner.call
        expect(cloned.title.length).to be <= 240
        expect(cloned.title).to start_with('Copy of')
      end
    end

    context 'when cloning with tags' do
      let(:tag1) { Helpdesk::Tag.create!(name: 'tag1', account: @account) }
      let(:tag2) { Helpdesk::Tag.create!(name: 'tag2', account: @account) }

      before do
        source_article.tags << [tag1, tag2]
        source_article.save
      end

      it 'copies tags to cloned article' do
        cloned = cloner.call
        expect(cloned.tags.count).to eq(source_article.tags.count)
        expect(cloned.tags.pluck(:name)).to match_array(source_article.tags.pluck(:name))
      end

      it 'does not duplicate tags if they already exist' do
        cloned = cloner.call
        expect(cloned.tags).to include(tag1)
        expect(cloned.tags).to include(tag2)
        expect(cloned.tags.count).to eq(2)
      end

      it 'skips adding tag if already present on cloned article' do
        allow_any_instance_of(Solution::Article).to receive(:dup).and_wrap_original do |method|
          result = method.call
          result.tags << tag1
          result
        end
        cloned = cloner.call
        expect(cloned.tags.count).to eq(2)
        expect(cloned.tags.pluck(:name)).to match_array(%w[tag1 tag2])
      end
    end

    context 'when cloning article with keywords' do
      before do
        source_article.keywords = %w[test keywords]
        source_article.save
      end

      it 'preserves keywords from source article' do
        cloned = cloner.call
        expect(cloned.keywords).to match_array(%w[test keywords])
      end
    end

    context 'when cloning with attachments' do
      let(:attachment) { build_article_attachment(attachable: source_article) }
      let(:handler_double) { double('AttachmentAssociationHandlerV2', call: true) }

      before do
        allow(source_article).to receive(:attachments_from_version).and_return([attachment])
        allow(source_article).to receive(:cloud_attachments_from_version).and_return([])
      end

      it 'calls AttachmentAssociationHandlerV2 with correct parameters' do
        expect(Articles::AttachmentAssociationHandlerV2).to receive(:new).with(
          params: hash_including(
            article: kind_of(Solution::Article),
            attachments: [attachment.id],
            cloud_attachments: []
          )
        ).and_return(handler_double)
        cloned = cloner.call
        expect(cloned).to be_persisted
      end
    end

    context 'when cloning with cloud files' do
      let(:cloud_file) do
        double('CloudFile',
          url: 'https://drive.google.com/file/test',
          filename: 'test.pdf',
          application: double('Application', name: 'google_drive')
        )
      end
      before do
        allow(source_article).to receive(:attachments_from_version).and_return([])
        allow(source_article).to receive(:cloud_attachments_from_version).and_return([cloud_file])
      end

      it 'copies cloud files to cloned article' do
        expect(Articles::AttachmentAssociationHandlerV2).to receive(:new).with(
          params: hash_including(
            article: kind_of(Solution::Article),
            attachments: [],
            cloud_attachments: array_including(
              hash_including(
                attachment_url: 'https://drive.google.com/file/test',
                name: 'test.pdf',
                provider: 'google_drive'
              )
            )
          )
        ).and_call_original
        cloned = cloner.call
        expect(cloned).to be_persisted
      end
    end

    context 'when cloning article without attachments' do
      before do
        allow(source_article).to receive(:attachments_from_version).and_return([])
        allow(source_article).to receive(:cloud_attachments_from_version).and_return([])
      end

      it 'does not call attachment handler when no attachments exist' do
        expect(Articles::AttachmentAssociationHandlerV2).not_to receive(:new)
        cloner.call
      end
    end

    context 'when cloning with parent parameter' do
      before do
        @account.account_additional_settings[:supported_languages] = %w[fr es]
        @account.account_additional_settings.save
      end

      after do
        @account.account_additional_settings[:supported_languages] = nil
        @account.account_additional_settings.save
      end

      let(:original_parent) do
        article = get_permanent_article
        article.folder = source_folder
        article.save!
        article
      end

      let(:child_source) do
        Solution::Article.create!(
          title: 'Child Article',
          description: '<p>Child content</p>',
          folder_id: source_folder.id,
          user_id: @agent.id,
          account_id: @account.id,
          workspace_id: source_folder.workspace_id,
          status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published],
          art_type: 2,
          parent_id: original_parent.id,
          language: 'es'
        )
      end

      let(:cloned_parent) do
        article = get_permanent_article
        article.folder = destination_folder
        article.save!
        article
      end

      subject(:cloner_with_parent) do
        described_class.new(
          article: child_source,
          destination_folder_id: destination_folder.id,
          parent: cloned_parent
        )
      end

      it 'sets the new parent on cloned article' do
        cloned = cloner_with_parent.call
        expect(cloned).to be_persisted
        expect(cloned.parent).to eq(cloned_parent)
        expect(cloned.parent_id).to eq(cloned_parent.id)
        expect(cloned.language).to eq('es')
      end
    end

    context 'when article save fails' do
      before do
        allow_any_instance_of(Solution::Article).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(source_article))
      end

      it 'returns nil' do
        result = cloner.call
        expect(result).to be_nil
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Article clone failed/)
        cloner.call
      end

      it 'does not create a new article' do
        expect { cloner.call }.not_to change { Solution::Article.count }
      end
    end
  end
end
