# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module ServiceItems
        module Payload
          include ServiceBot::FreddyCallbackHandlers::Gchat::Common
          SUGGESTION_COUNT = 3

          private

          def template_params(scope)
            {
              items: items_to_display,
            }.merge(template_common_values(scope, feedback_property: 'catalog_items'))
          end

          def items_to_display
            items = Catalog::ItemBlueprint.render_as_hash(suggested_items, view: :gchat_suggested_items_view)
            items.map { |item| item.merge(url: gchat_catalog_item_url_with_tracking(item[:url])) }
          end

          def gchat_catalog_item_url_with_tracking(base_url)
            url = base_url.to_s
            return url if url.blank?

            separator = url.include?('?') ? '&' : '?'
            "#{url}#{separator}trace_id=#{trace_id}&conversation_id=#{@params[:conversation_id]}"
          end

          def suggested_items
            @items.first(SUGGESTION_COUNT)
          end

          def template_values
            ServiceBot::TemplateValues::ServiceItems.new(params: params).call
          end

          def params
            {
              params: @params,
              result_items: @items
            }
          end

          def context_switch?
            @params[:channel_context][:scope].eql?('GROUP') && !public?
          end

          def context_switch_message
            ServiceBot::FreddyCallbackHandlers::Gchat::ContextSwitchMessageBuilder.new(params: @params).call if context_switch?
          end
        end
      end
    end
  end
end
