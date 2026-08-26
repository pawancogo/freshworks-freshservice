# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Portal::Helpers::Article, type: :helper do
  let(:article) do
    double(
      'Article',
      to_liquid: double('ToLiquid', id: 1, url: '/article/1', target: 'active').tap do |to_liquid_double|
        allow(to_liquid_double).to receive(:[]).with('id').and_return(1)
        allow(to_liquid_double).to receive(:[]).with('title').and_return('Article 1')
      end
    ).tap do |article_double|
      allow(article_double).to receive(:[]).with('id').and_return(1)
      allow(article_double).to receive('id').and_return(1)
      allow(article_double).to receive('thumbs_up_url').and_return('/thumbs_up')
      allow(article_double).to receive('feedback_url').and_return('/feedback')
    end
  end

  let(:user) { double('User', id: 123) }
  let(:token) { '1234_token' }
  let(:folder) { {'articles_count' => 5, 'articles' => [article, article], 'url' => '/article/1'} }
  let(:attachment) do
    double('Attachment', to_liquid: double('ToLiquid', filename: 'test_attachment', url: '/attachment/article', delete_url: '', active: true, size: 1))
  end
  let(:cloud_file) do
    double('CloudFile', to_liquid: double('ToLiquid', filename: 'test_cloud', url: '/attachment/article', delete_url: '', provider: 'mee_cloud'))
  end

  before do
    allow(helper).to receive(:t).with('attachment').and_return('attachment')
    allow(helper).to receive(:t).with('attachments').and_return('attachments')
    allow(helper).to receive(:t).with('helpdesk.tickets.attachments_virus_scan_info').and_return('Virus scan info for attachments')
    allow(User).to receive(:current).and_return(user)
    allow(@context).to receive(:params).and_return({ jwt: token })
    allow(helper).to receive(:render_for_ml?).and_return(false)
    allow(helper).to receive(:@is_requester).and_return(false)
  end

  describe '#article_attachments' do
    context 'when article has no attachments or cloud files' do
      before do
        allow(article).to receive(:attachments).and_return([])
        allow(article).to receive(:cloud_files).and_return([])
      end

      it 'returns an empty string' do
        result = helper.article_attachments(article)
        expect(result).to eq('')
      end
    end
  end

  describe '#article_list' do
    context 'when folder has articles' do
      it 'generates a list of articles with a see more link' do
        result = helper.article_list(folder, 1)
        expect(result).to include('<a href="/article/1" class="see-more">See all 5 articles</a>')
      end
    end

    context 'when folder has articles and reject_article is given' do
      let(:reject_article) { {'id' => 1} }

      it 'excludes the rejected article from the list' do
        result = helper.article_list(folder, 5, reject_article)
        expect(result).to include('<ul>')
        expect(result).not_to include('Article 1')
      end
    end
  end

  describe '#link_to_see_all_articles' do
    it 'generates a link to see all articles' do
      result = helper.link_to_see_all_articles(folder)
      expect(result).to include('See all 5 articles')
    end
  end

  describe '#related_articles_list' do
    context 'when article has related articles' do
      before do
        allow(article).to receive(:related_articles).and_return([article])
      end

      it 'generates a list of related articles' do
        result = helper.related_articles_list(article)
        expect(result).to include('Article 1')
      end
    end
  end

  describe '#suggested_articles' do
    context 'when there are suggested articles' do
      before do
        @context = double('Context')
        action_view = double('ActionView')
        allow(@context).to receive(:registers).and_return({ action_view: action_view })
        allow(action_view).to receive(:assigns).and_return({ 'jwt_hash' => { article: [{ id: 1, title: 'Suggested Article', desc_un_html: 'Description' }] } })
        allow(action_view).to receive(:params).and_return({ 'jwt' => token })
      end

      it 'Empty suggested articles' do
        result = helper.suggested_articles(article)
        expect(result).to be_nil
      end
    end
  end

  describe '#related_articles' do
    context 'when there are suggested articles' do
      before do
        @context = double('Context')
        action_view = double('ActionView')
        allow(@context).to receive(:registers).and_return({ action_view: action_view })
        allow(action_view).to receive(:assigns).and_return({ 'jwt_hash' => { article: [{ id: 1, title: 'Related Article', desc_un_html: 'Description' }] } })
        allow(action_view).to receive(:params).and_return({ 'jwt' => token })
      end

      it 'generates related articles' do
        allow(helper).to receive(:render_for_ml?).and_return(true)
        result = helper.related_articles(article)
        expect(result).to include('Related Articles')
      end
    end
  end

  describe '#more_articles_in_folder' do
    context 'when there are more articles' do
      it 'generates related articles' do
        allow(helper).to receive(:render_for_ml?).and_return(true)
        result = helper.more_articles_in_folder(folder)
        expect(result).to include('More articles in')
      end
    end
  end

  describe '#article_voting' do
    context 'when the article has not been voted by the user and is not for ML' do
      before do
        allow(article).to receive(:voted_by_user?).and_return(false)
        allow(helper).to receive(:t).and_return('Translated Text')
      end

      it 'generates the correct HTML result' do
        result = helper.article_voting(article)
        expect(result).to include('data-user-id="123"')
        expect(result).to include('data-article-id="1"')
        expect(result).to include('vote-up a-link btn btn-primary')
        expect(result).to include('vote-down a-link btn btn-secondary')
      end
    end

    context 'when the article is voted by the user and is not for ML' do
      before do
        allow(article).to receive(:voted_by_user?).and_return(true)
      end

      it 'generates nil result without the voting buttons' do
        result = helper.article_voting(article)
        expect(result).to be_nil
      end
    end

    context 'when the article is for ML render_for_ml? is true' do
      before do
        @decoded_sas_token = double('DecodedSasToken')
        @token = 'jwt_token'
        allow(@decoded_sas_token).to receive(:[]).with('ticket_id').and_return('ticket_123')
        allow(helper).to receive(:t).and_return('Translated Text')
        allow(helper).to receive(:render_for_ml?).and_return(true)
        allow(article).to receive(:voted_by_user?).and_return(false)
      end

      it 'generates the correct HTML result for ML with the translated feedback text' do
        result = helper.article_voting(article)
        expect(result).to include('<p class="article-vote sas_voting_container"')
        expect(result).to include('data-user-id="123"')
        expect(result).to include('data-article-id="1"')
      end
    end

    context 'when article has an upvote URL' do
      it 'generates the thumbs up URL correctly' do
        allow(helper).to receive(:render_for_ml?).and_return(false)
        allow(article).to receive(:thumbs_up_url).and_return('/thumbs_up')
        allow(helper).to receive(:t).and_return('Translated Text')
        result = helper.article_voting_up(article)
        expect(result).to include('data-href="/thumbs_up"')
      end
    end

    context 'when article has a downvote URL' do
      it 'generates the thumbs down URL correctly' do
        allow(helper).to receive(:render_for_ml?).and_return(false)
        allow(article).to receive(:feedback_url).and_return('/feedback')
        allow(helper).to receive(:t).and_return('Translated Text')
        result = helper.article_voting_down(article)
        expect(result).to include('data-href="/feedback"')
      end
    end
  end
end
