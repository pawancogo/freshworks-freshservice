# frozen_string_literal: true

require 'spec_helper'

RSpec.describe SetupFreddyInsightsWorker do
  describe '#perform' do
    it 'calls SetupFreddyInsights' do
      migration_instance = instance_double(SetupFreddyInsights)
      expect(SetupFreddyInsights).to receive(:new).and_return(migration_instance)
      expect(migration_instance).to receive(:call)
      SetupFreddyInsightsWorker.new.perform
    end
  end
end
