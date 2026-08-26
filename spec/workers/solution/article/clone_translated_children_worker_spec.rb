# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::Article::CloneTranslatedChildrenWorker, type: :worker do
  describe '#perform' do
    it 'calls Solution::BulkCloneChildren with args' do
      args = { 'article_mapping' => { '1' => 2, '3' => 4 } }
      service_instance = instance_double(Solution::BulkCloneChildren)
      expect(Solution::BulkCloneChildren).to receive(:new).with(hash_including('article_mapping' => { '1' => 2, '3' => 4 })).and_return(service_instance)
      expect(service_instance).to receive(:call)
      described_class.new.perform(args)
    end
  end
end
