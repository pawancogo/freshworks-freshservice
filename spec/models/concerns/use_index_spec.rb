# frozen_string_literal: true
require 'spec_helper'
RSpec.describe UseIndex, type: :model do
  before do
    stub_const('DummyUseIndexModel', Class.new(ApplicationRecord) do
      self.table_name = 'users'
      include UseIndex
    end)
  end

  describe '.use_index' do
    it 'is added as a class method' do
      expect(DummyUseIndexModel).to respond_to(:use_index)
    end

    it 'delegates to .from with FORCE INDEX clause' do
      expect(DummyUseIndexModel).to receive(:from).with("#{DummyUseIndexModel.table_name} FORCE INDEX(my_index)")
      DummyUseIndexModel.use_index('my_index')
    end

    it 'returns an ActiveRecord::Relation to allow chaining' do
      allow(DummyUseIndexModel).to receive(:from).and_call_original
      relation = DummyUseIndexModel.use_index('primary')
      expect(relation).to be_a(ActiveRecord::Relation)
    end
  end
end
