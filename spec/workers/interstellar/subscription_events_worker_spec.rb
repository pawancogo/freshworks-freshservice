# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Interstellar::SubscriptionEventsWorker do
  describe '#perform' do
    it 'calls SubscriptionEventsWorker.perform' do
      Sidekiq::Testing.inline! do
        expect { Interstellar::SubscriptionEventsWorker.perform_async({ event: :subscription_updated }) }.not_to raise_error
      end
    end
  end
end