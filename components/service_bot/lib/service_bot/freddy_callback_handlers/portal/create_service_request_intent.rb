# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class CreateServiceRequestIntent < BaseIntent
        DATE_FORMAT = '%Y-%m-%d'
        TIME_FORMAT = '%I:%M %p'

        def call
          if validator.valid? && place_service_request
            post_message_to_handler
          else
            ServiceBot::FreddyCallbackHandlers::Portal::SrPartialFormFillIntent.new(params: @params).call
          end
        end

        private

        def validator
          @_validator ||= ServiceBot::ServiceRequestFieldValidator.new(params: @params)
        end

        def place_service_request
          place_order.execute
        end

        def template_params
          { message: I18n.t('integrations.portal_template.ticket_confirmation', item_name: item.name), ticket: place_order.service_request }
        end

        def place_order
          @_place_order ||= ServiceBot::Services::SrPlaceOrder.new(
            item: item,
            payload: service_request_params,
            channel: :portal
          )
        end

        def service_request_params
          processed_fields.merge(requester_email: @current_user.email)
        end

        def processed_fields
          intent_meta[:fields].each_with_object({}) do |field, output|
            next unless item_fields[field[:name]]
            if custom_date_time_field?(field[:name])
              date = DateTime.parse(field[:value])
              output["#{field[:name]}_date".to_sym] = date.strftime(DATE_FORMAT)
              output["#{field[:name]}_time".to_sym] = date.strftime(TIME_FORMAT)
            else
              output[field[:name].to_sym] = field[:value]
            end
          end
        end

        def custom_date_time_field?(name)
          item_fields[name].service_field_type.eql?(:custom_date_time)
        end

        def item_fields
          @_item_fields ||= validator.item_fields_map
        end

        def item
          @_item ||= @current_account.catalog_items.find_by(id: intent_meta[:service_item_id])
        end

        def template_name
          :create_service_request
        end

        def mime_type
          'card/tickets'
        end
      end
    end
  end
end
