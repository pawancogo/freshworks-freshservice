# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Portal
      module ServiceRequest
        class PlaceServiceRequest
          def initialize(params:)
            @params = params
          end

          def call
            return failure_response if item.blank?
            send_feedback_to_freddy
            success_response
          end

          private

          def item
            @_item ||= Account.current.catalog_items.exclude_archived_ws.active.visible.visible_to_user(User.current).find_by(id: catalog_item_id)
          end

          def send_feedback_to_freddy
            ServiceBot::Freddy::Feedback.new(trace_id: @params['metadata']['trace_id'], property: :browse_service_catalog_clicked, params: freddy_feedback_payload).call
          end

          def freddy_feedback_payload
            {
              is_helpful: true,
              event_source: event_source,
              item_display_id: catalog_item_id,
              conversation_id: @params.dig(:metadata, :conversation_id)
            }
          end

          def event_source
            ServiceBot::EVENT_SOURCE[@params['channel_type'].downcase.to_sym] || 'support_portal'
          end

          def catalog_item_id
            @params.dig(:data, :service_item_id)
          end

          def success_response
            ServiceBot::ExperienceHandler::Portal::Response.new(@params, data: data).call
          end

          def data
            { redirect_url: "#{ServiceBot::SUPPORT_PORTAL_ACTION_IDS_URLS[@params['action_id'].to_sym]}/#{item.display_id}"}
          end

          def failure_response
            error_details = ['place_service_request_action_failed', I18n.t("integrations.portal_template.item_not_found"), 404]
            error_code, error_message, response_code = error_details
            ServiceBot::ExperienceHandler::Portal::Response.new(
              @params,
              error: {
                code: error_code,
                message: error_message
              },
              response_code: response_code
            ).call
          end
        end
      end
    end
  end
end
