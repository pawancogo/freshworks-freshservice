# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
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
              group_id: @params.dig(:channel_context, :group_id),
              parent_thread_id: parent_thread_id,
              ext_channel_id: ext_channel_id,
              conversation_id: @params[:conversation_id],
              message_id: @params.dig(:message_id),
              freddy_feedback: freddy_feedback
            }.with_indifferent_access
          end

          def field_value_map
            validator.valid_fields.each_with_object({}) do |field, output|
              output[field['name']] = field['value']
            end
          end

          def parent_thread_id
            @params.dig(:channel_context, :channel_thread_id) || @params.dig(:channel_context, :channel_message_id) || @params.dig(:channel_context, :dm_thread_id)
          end

          def ext_channel_id
            @params.dig(:channel_context, :external_group_id) || @params.dig(:channel_context, :ext_channel_id)
          end

          def item_url
            "#{item.catalog_item_url}?trace_id=#{@params.dig(:message_id)}&conversation_id=#{@params[:conversation_id]}"
          end

          def freddy_feedback
            complex_form_intent? ? :browse_service_catalog_clicked : :place_request_partial_form
          end
        end
      end
    end
  end
end
