# frozen_string_literal: true

module Policy
  module Policies
    module Ticket
      # Bidirectional converter between frontend reward/deduction format and DB canonical format.
      #
      # Each theme (reliability, quality, effort) has metrics (due_by, resolution_note, etc.)
      # and each metric has separate deduction & reward score rules.
      #
      # Frontend sends per metric:  { deductions: { any: [...] }, rewards: { any: [...] } }
      # DB stores per metric:       { any: [sorted_deductions..., sorted_rewards...] }

      # sample request action data - "{\"action_data\":{\"theme_weightages\":{\"reliability\":0,\"quality\":0,\"effort\":100},\"conditions\":{\"all\":[{\"effort\":{\"ticket_updates_by_requester\":{\"deductions\":{\"any\":[{\"operator\":\"greater_than\",\"field_type\":\"requester_update_frequency\",\"evaluate_on\":\"requester\",\"value\":2,\"score\":-10}]},\"rewards\":{\"any\":[{\"operator\":\"lesser_than_or_equal\",\"field_type\":\"requester_update_frequency\",\"evaluate_on\":\"requester\",\"value\":1,\"score\":30}]}},\"requester_response_count\":{\"deductions\":{\"any\":[{\"operator\":\"greater_than\",\"field_type\":\"requester_response_count\",\"evaluate_on\":\"requester\",\"value\":3,\"score\":-30}]},\"rewards\":{\"any\":[]}}}}]}}}"

      # .call(frontend → DB canonical(on create/update)) - Sample Result: "{\"theme_weightages\":{\"reliability\":0,\"quality\":0,\"effort\":100},\"conditions\":{\"effort\":{\"ticket_updates_by_requester\":{\"any\":[{\"operator\":\"greater_than\",\"field_type\":\"requester_update_frequency\",\"evaluate_on\":\"requester\",\"value\":2,\"score\":-10},{\"operator\":\"lesser_than_or_equal\",\"field_type\":\"requester_update_frequency\",\"evaluate_on\":\"requester\",\"value\":1,\"score\":30}]},\"requester_response_count\":{\"any\":[{\"operator\":\"greater_than\",\"field_type\":\"requester_response_count\",\"evaluate_on\":\"requester\",\"value\":3,\"score\":-30}]}}}}"

      # .expand_to_response_format(DB canonical → frontend  (on API read)) - It should be same as UI request payload
      class XlaActionDataNormalizer
        class << self
          def call(action_data)
            theme_blocks = action_data.dig(:conditions, :all)
            action_data[:conditions] = theme_blocks.each_with_object({}) do |theme_block, condition_hash|
              condition_hash.merge!(transform_metrics(theme_block) { |rule| flatten_rule(rule) })
            end
            action_data
          end

          def expand_to_response_format(action_data)
            # Convert persisted theme-keyed hash back to UI format conditions[:all].
            action_data[:conditions] = {
              all: action_data[:conditions].map do |theme, rules_hash|
                transform_metrics({ theme => rules_hash }) { |rule| split_rule(rule) }
              end
            }
            action_data
          end

          private

          # Walks theme_block → theme → metrics → rule, yielding each rule to the block.
          def transform_metrics(theme_block)
            theme_block.transform_values do |metrics|
              metrics.transform_values do |rule|
                yield(rule)
              end
            end
          end

          # --- Normalize (save path) ---
          # Merges rewards + deductions into a single sorted array.
          def flatten_rule(rule)
            { any: sort_by_score(Array(rule.dig(:deductions, :any)) + Array(rule.dig(:rewards, :any))) }
          end

          def sort_by_score(conditions)
            conditions.sort_by do |c|
              score = c[:score].to_i
              (score < 0) ? [0, score] : [1, -score]
            end
          end

          # --- Expand (read path) ---
          # Splits flat any into rewards (score > 0) and deductions (score < 0).
          def split_rule(rule)
            conditions = rule[:any]
            rewards = []
            deductions = []
            conditions.each do |c|
              score = c[:score].to_i
              if score > 0
                rewards << c
              elsif score < 0
                deductions << c
              end
            end
            { deductions: { any: deductions }, rewards: { any: rewards } }
          end
        end
      end
    end
  end
end
