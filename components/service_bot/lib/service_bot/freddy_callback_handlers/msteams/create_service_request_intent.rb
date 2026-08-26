# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      class CreateServiceRequestIntent
        include ServiceBot::FreddyCallbackHandlers::SrFormStatus
        include ServiceBot::Message::Scope
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePublicHandler
        }

        def initialize(params:)
          @params = params
          @current_account = Account.current
          @current_user = User.current
        end

        def call
          if validator.valid? && place_service_request
            notify_user
          else
            ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill.new(params: params_with_form_fill_status).call
          end
        end

        private

        def place_order
          @_place_order ||= ServiceBot::Services::SrPlaceOrder.new(
            item: item,
            payload: service_request_params,
            channel: :ms_teams
          )
        end

        def notify_user
          HANDLER[type].new(params: construct_message_params).call
        end

        def construct_message_params
          @params.merge(item_name: item.name, ticket: place_order.ticket)
        end

        def validator
          @_validator ||= ServiceBot::ServiceRequestFieldValidator.new(params: @params)
        end

        def item
          @_item ||= @current_account.catalog_items.find_by(id: intent_meta[:service_item_id])
        end

        def place_service_request
          place_order.execute
        end

        def service_request_params
          processed_fields.merge(requester_email: @current_user.email)
        end

        def processed_fields
          intent_meta[:fields].each_with_object({}) do |field, output|
            next unless item_fields[field[:name]]
            if custom_date_time_field?(field[:name])
              date = DateTime.parse(field[:value])
              output["#{field[:name]}_date".to_sym] = date.strftime('%Y-%m-%d')
              output["#{field[:name]}_time".to_sym] = date.strftime("%I:%M %p")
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

        def type
          private? ? :private : :public
        end

        def private?
          dm_scope? || item.private_item?
        end
      end
    end
  end
end
