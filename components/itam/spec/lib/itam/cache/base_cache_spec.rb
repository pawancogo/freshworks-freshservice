# frozen_string_literal: true

RSpec.describe Itam::Cache::BaseCache, type: :unit do
  describe '#collect_data_from_response' do
    it 'raises NotImplementedError if collect_data_from_response is not implemented in the child class' do
      module Itam
        module Cache
          class DummyCache < BaseCache
          end
        end
      end

      response = { some: 'response' }
      fields = [:some_field]
      expect { Itam::Cache::DummyCache.safe_send(:collect_data_from_response, response, fields) }.to raise_error(NotImplementedError, 'Subclasses must implement #collect_data_from_response')
    end
  end
end
