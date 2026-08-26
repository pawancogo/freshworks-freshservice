# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module Unknown
        class Group
          include ServiceBot::FreddyCallbackHandlers::Unknown::CommonMethods
          RESULTS_NOT_FOUND_INTENT_TYPES = %w[service_items solution_articles hybrid].freeze

          def initialize(params:)
            @params = params
          end

          def call
            unknown_intent_handler.new(params: @params).call
          end

          private

          def unknown_intent_handler
            if RESULTS_NOT_FOUND_INTENT_TYPES.include?(intent_type.to_s)
              ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::ResultsNotFound
            else
              ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::Default
            end
          end

          def intent_type
            intent.eql?('unknown') ? nlu_intent : intent
          end

          def nlu_intent
            @params[:responses].first[:nlu_intent]
          end

          def intent
            @params[:responses].first[:intent_type]
          end
        end
      end
    end
  end
end
