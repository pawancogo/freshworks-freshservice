# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module SrReviewIntent
        # Builds render-ready params for gchat_sr_review (keeps templates free of business logic).
        class RenderedTemplateParams
          def self.build(template_params)
            new(template_params).to_h
          end

          def initialize(template_params)
            @p = template_params.with_indifferent_access
          end

          def to_h
            item_name = @p[:item_name].presence
            has_fields = @p[:has_fields]
            label_value_map = normalize_label_value_map(@p[:label_value_map])

            @p.merge(
              item_name: item_name,
              has_fields: has_fields,
              label_value_map: label_value_map,
              review_message: review_message(has_fields: has_fields, item_name: item_name),
              label_value_display_lines: label_value_display_lines(label_value_map)
            )
          end

          private

          def review_message(has_fields:, item_name:)
            if has_fields
              ServiceBot::ViewHelper.random_description(
                'integrations.service_bot.gchat.sr_review',
                item_name: item_name
              )
            else
              I18n.t('integrations.service_bot.gchat.sr_confirmation', item_name: item_name.to_s)
            end
          end

          def normalize_label_value_map(map)
            map.is_a?(Array) ? map : []
          end

          def label_value_display_lines(label_value_map)
            label_value_map.map { |field| format_field_line(field) }
          end

          def format_field_line(field)
            f = field.with_indifferent_access
            "<b>#{f[:label]}</b>:\n #{f[:value]}"
          end
        end
      end
    end
  end
end
