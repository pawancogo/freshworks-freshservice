# frozen_string_literal: true
module Channel
  module Journeys
    class EmailNotificationsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      include ::Journeys::ApiHelper

      before_action :require_feature, :validate_params
      skip_before_action :load_object, :build_object

      def trigger_notification
        case params['entity_type']
        when 'task'
          handle_notifications_for_collection(params['type'], find_tasks(params['ids'].split(',').map(&:to_i)))
        when 'journey_request'
          handle_notifications_for_collection(params['type'], ::Journeys::ApiHelper.fetch_journey_requests(params['ids'], false))
        else
          render_request_error(:invalid_entity_type, :bad_request) # Handle unknown entity_type
          return
        end

        head :accepted
      end

      private

      def handle_notifications_for_collection(notification_type, entities)
        Rails.logger.info "Notification for #{notification_type} begins."
        Rails.logger.info "Total entity records :: #{entities&.count}"
        entities&.each do |entity|
          send_notification_for(notification_type, entity)
        end
      end

      def validate_params
        unless params['entity_type'].present? && %w[task journey_request].include?(params['entity_type'])
          render_request_error(:missing_or_invalid_entity_type, :bad_request)
          return
        end
        render_request_error(:missing_ids, :bad_request) if params['ids'].blank?
      end

      def find_tasks(task_ids)
        Account.current.itil_tasks.where(id: task_ids)
      end

      def send_notification_for(notification_type, mod)
        [
          [:owner, :agent_notification?],
          [:requester, :requester_notification?]
        ].each do |user_key, permission_check|
          next if Itil::EmailNotificationConstants::JOURNEY_GROUP_NOTIFICATIONS.include?(notification_type) && user_key.eql?(:requester)
          Itil::Notifier.send_with_sidekiq(:send_journey_notification, notification_type, mod, user_key, permission_check)
        end
      end

      def require_feature
        render_request_error(:require_feature, 403) unless Account.current.journeys_enabled?
      end
    end
  end
end
