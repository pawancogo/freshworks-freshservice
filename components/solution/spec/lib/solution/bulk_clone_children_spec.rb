# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::BulkCloneChildren, type: :unit do
  describe '#call' do
    let(:article_mapping) do
      {
        1 => 10,
        2 => 20,
        3 => 30
      }
    end
    let(:args) { { article_mapping: article_mapping } }
    let(:service) { described_class.new(args) }

    it 'calls CloneChildren for each article pair in the mapping' do
      cloner1 = instance_double(Solution::Article::CloneChildren)
      cloner2 = instance_double(Solution::Article::CloneChildren)
      cloner3 = instance_double(Solution::Article::CloneChildren)

      expect(Solution::Article::CloneChildren).to receive(:new).with(
        parent_article_id: 1,
        cloned_parent_article_id: 10
      ).and_return(cloner1)

      expect(Solution::Article::CloneChildren).to receive(:new).with(
        parent_article_id: 2,
        cloned_parent_article_id: 20
      ).and_return(cloner2)

      expect(Solution::Article::CloneChildren).to receive(:new).with(
        parent_article_id: 3,
        cloned_parent_article_id: 30
      ).and_return(cloner3)

      expect(cloner1).to receive(:call)
      expect(cloner2).to receive(:call)
      expect(cloner3).to receive(:call)

      service.call
    end

    context 'when article mapping is empty' do
      it 'does not call CloneChildren' do
        service = described_class.new(article_mapping: {})
        expect(Solution::Article::CloneChildren).not_to receive(:new)
        service.call
      end
    end
  end
end
