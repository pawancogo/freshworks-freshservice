# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntry
      class ResponseTransformer < ApplicationService
        attr_accessor :response_hash, :options

        VIEW_TYPE_VS_TRANSFORMER = {
          private_index: TimeTracking::Transformers::TimeEntry::PrivateIndexTransformer,
          private_show: TimeTracking::Transformers::TimeEntry::PrivateShowTransformer,
          public_index: TimeTracking::Transformers::TimeEntry::PublicIndexTransformer,
          public_show: TimeTracking::Transformers::TimeEntry::PublicShowTransformer
        }

        def initialize(response_hash = nil, options = {})
          @response_hash = response_hash
          @options = options
        end

        def call
          VIEW_TYPE_VS_TRANSFORMER[options[:view].to_sym].new(response_hash, options).call
        end
      end
    end
  end
end
