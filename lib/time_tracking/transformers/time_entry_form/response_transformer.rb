# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntryForm
      class ResponseTransformer < ApplicationService
        attr_accessor :response_hash, :options

        VIEW_TYPE_VS_TRANSFORMER = {
          private_api: TimeTracking::Transformers::TimeEntryForm::PrivateApiTransformer,
          public_api: TimeTracking::Transformers::TimeEntryForm::PublicApiTransformer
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
