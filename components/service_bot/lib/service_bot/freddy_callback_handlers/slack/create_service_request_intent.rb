# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      class CreateServiceRequestIntent
        include ServiceBot::FreddyCallbackHandlers::SrFormStatus
        include ServiceBot::Message::Scope
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePublicHandler
        }

        def initialize(params:)
          @params = params
          @current_account = Account.current
          @current_user = User.current
        end

        def call
          if validator.valid? && place_service_request
            HANDLER[type].new(params:  @params.merge(success_message: success_message_for_user, ticket: place_order.ticket)).call
            add_emoji_to_thread
          else
            ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill.new(params: params_with_form_fill_status).call
          end
        end

        private

        def add_emoji_to_thread
          ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper.new(params: @params, emoji_name: 'admission_tickets').call
        end

        def place_order
          @_place_order ||= ServiceBot::Services::SrPlaceOrder.new(
            item: item,
            payload: service_request_params,
            channel: :slack
          )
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

        def success_message_for_user
          ServiceBot::ViewHelper.random_description(
            success_msg_description,
            { homepage_link: place_order.ticket.support_url, item_name: item.name }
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

        def success_msg_description
          if item.document? && item.auto_gen_document
            'integrations.slack_template.document_autogen'
          else
            'integrations.slack_template.sr_created'
          end
        end

        def type
          private? ? :private : :public
        end

        def private?
          return false if @current_account.mee_channel_form_filling_disabled? && group_scope?

          dm_scope? || !@current_account.multiturn_support_in_slack_channel? || item.private_item?
        end
      end
    end
  end
end
