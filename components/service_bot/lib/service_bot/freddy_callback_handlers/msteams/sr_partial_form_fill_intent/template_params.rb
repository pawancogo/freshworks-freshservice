# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module SrPartialFormFillIntent
        class TemplateParams
          include ServiceBot::FreddyCallbackHandlers::SrPartialFormFillHelper
          include ServiceBot::Message::Scope
          def initialize(params:)
            @params = params
            @account = Account.current
          end
          def call
            template_params
          end

          private

          def template_params
            {
              item_name: item.name,
              display_id: item.display_id,
              field_value_map: field_value_map,
              item_url: item_url,
              complex: complex_form? && complex_form_intent?,
              button_label: button_label,
              display_message: display_message,
              scope: scope,
              conversation_id: @params[:conversation_id],
              trace_id: @params[:message_id],
              freddy_feedback: feedback_type,
              ext_conversation_id: @params.dig(:channel_context, :ext_conversation_id),
              ext_conversation_type: @params.dig(:channel_context, :ext_conversation_type)
            }.with_indifferent_access
          end

          def field_value_map
            validator.valid_fields.each_with_object({}) do |field_map, output|
              field = validator.item_fields_map[field_map['name']]
              case
              when field.service_field_type.eql?(:custom_date_time) && field.date_only?
                output["#{field_map['name']}_date"] = DateTime.parse(field_map['value']).strftime('%Y-%m-%d')
              when field.service_field_type.eql?(:custom_date_time)
                output["#{field_map['name']}_date"] = DateTime.parse(field_map['value']).strftime('%Y-%m-%d')
                output["#{field_map['name']}_time"] = DateTime.parse(field_map['value']).strftime("%H:%M")
              else
                output[field_map['name']] = field_map['value']
              end
            end
          end

          def item_url
            "#{item.catalog_item_url}?trace_id=#{@params.dig(:message_id)}&conversation_id=#{@params[:conversation_id]}"
          end

          def feedback_type
            complex_form_intent? ? :browse_service_catalog_clicked : :place_request_partial_form
          end
        end
      end
    end
  end
end
