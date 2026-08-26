# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::Article::BulkCloneArticlesWorker, type: :worker do
  describe '#perform' do
    it 'calls PrimaryAndSecondary with args' do
      args = {
        'account_id' => 1,
        'article_ids' => [10, 20],
        'destination_folder_id' => 5,
        'include_translated' => true
      }
      clone_instance = instance_double(Solution::BulkCloneArticles::PrimaryAndSecondary, call: nil)

      expect(Solution::BulkCloneArticles::PrimaryAndSecondary).to receive(:new).with(args).and_return(clone_instance)
      expect(clone_instance).to receive(:call)

      described_class.new.perform(args)
    end
  end
end
