# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Interstellar::CustomEventsWorker do

  describe '#perform' do
    it 'calls CustomEventsWorker.perform' do
      Sidekiq::Testing.inline! do
        expect { Interstellar::CustomEventsWorker.perform_async({}) }.not_to raise_error
      end
    end
  end
end