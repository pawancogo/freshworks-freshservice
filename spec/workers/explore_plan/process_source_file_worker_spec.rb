# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ExplorePlan::ProcessSourceFileWorker do
  describe '#perform' do
    it 'calls ExplorePlan.process_source_file' do
      expect(ExplorePlan).to receive(:process_source_file).and_return(true)
      expect(ExplorePlan::ProcessSourceFileWorker.new.perform({})).to eq(true)
    end
  end
end
