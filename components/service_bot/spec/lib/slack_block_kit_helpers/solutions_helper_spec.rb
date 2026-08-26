# frozen_string_literal: true

require 'spec_helper'
RSpec.describe SlackBlockKitHelpers::SolutionsHelper do
  let(:params) do
    {
      trace_id: 1,
      conversation_id: 1,
      feedback_meta: {
        trace_id: 1,
        conversation_id: 1
      }
    }
  end

  describe '#self.url' do
    it 'when external article present returns the corrected url' do
      article = double('Article', title: 'Article 1', direct_url: 'article/1', external?: 'article/external')
      expect(SlackBlockKitHelpers::SolutionsHelper.url(article, params)).to eq(':spiral_note_pad: <article/1|Article 1>')
    end

    it 'when external article not present returns the corrected url' do
      article = double('Article', title: 'Article 1', direct_url: 'article/1', external?: nil)
      expect(SlackBlockKitHelpers::SolutionsHelper.url(article, params)).to eq(':spiral_note_pad: <article/1?trace_id=1&conversation_id=1|Article 1>')
    end
  end

  describe '#self.url_msteams' do
    it 'when external article present returns the corrected url_msteams' do
      article = double('Article', title: 'Article 1', direct_url: 'article/1', external?: 'article/external')
      expect(SlackBlockKitHelpers::SolutionsHelper.url_msteams(article, params)).to include('[Article 1](article/1)')
    end

    it 'when external article not present returns the corrected url_msteams' do
      article = double('Article', title: 'Article 1', direct_url: 'article/1', external?: nil)
      expect(SlackBlockKitHelpers::SolutionsHelper.url_msteams(article, params)).to include('[Article 1](article/1?trace_id=1&conversation_id=1')
    end
  end
end
