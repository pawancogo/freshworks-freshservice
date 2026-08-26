# frozen_string_literal: true

require_relative '../base_api_helper'

# Scheduled Task API Helper
#
# Provides helper methods for the scheduled task callback endpoints used by the
# task scheduler (e.g. approval_reminder, loaner_reminder). Used in request specs
# (type: :request) to hit POST /scheduled_task/approval_reminder with JWT auth.
#
# Endpoints:
#   POST /scheduled_task/approval_reminder — callback for approval reminder (module_type: ticket, journeyrequestactivity, etc.)
#
# Auth: params[:auth_key] must be a JWT signed with TaskSchedulerConfig['callback_secret'].
#
module Integration
  module Core
    module ScheduledTaskApiHelper
      include Integration::BaseApiHelper

      APPROVAL_REMINDER_PATH = '/scheduled_task/approval_reminder'

      # POST approval_reminder callback.
      # module_type_id: 1 = ticket, 7 = journeyrequestactivity (Itil::EmailNotificationConstants::REMINDER_MODULES_BY_ID).
      #
      # @param account_id [Integer] account id (used for shard lookup)
      # @param auth_key [String] JWT signed with callback_secret
      # @param module_type [Integer] REMINDER_MODULES_BY_ID key (1 ticket, 7 journeyrequestactivity)
      # @param module_id [Integer] id of the ticket / journey request activity / etc.
      # @param actor_id [Integer, nil] optional actor id for onboarding/offboarding
      # @param headers [Hash] optional extra headers
      def post_approval_reminder(account_id:, auth_key:, module_type:, module_id:, actor_id: nil, headers: {})
        params = {
          account_id: account_id,
          auth_key: auth_key,
          scheduled_task: { module_type: module_type, module_id: module_id }
        }
        params[:scheduled_task][:actor_id] = actor_id if actor_id.present?
        post APPROVAL_REMINDER_PATH, params: params, headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }.merge(headers)
      end
    end
  end
end
