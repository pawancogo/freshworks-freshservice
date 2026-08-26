# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RefreshPopularItems do
  describe '#perform' do
    it 'refreshes popular items cache' do
      popular_items_instance = instance_double(Catalog::PopularItems)
      expect(Catalog::PopularItems).to receive(:new).and_return(popular_items_instance)
      expect(popular_items_instance).to receive(:refresh_cache)
      described_class.new.perform({})
    end
  end
end
