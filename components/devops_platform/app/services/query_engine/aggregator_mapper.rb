# frozen_string_literal: true
module QueryEngine
  module AggregatorMapper
    DICTIONARY = { '1': 'all',
                   '2': 'atleast_one',
                   '3': 'atmost_one',
                   '4': 'specific',
                   '5': 'none' }.with_indifferent_access.freeze

    def self.get_mapped_aggregator(aggregator_enum)
      DICTIONARY[aggregator_enum]
    end
  end
end
