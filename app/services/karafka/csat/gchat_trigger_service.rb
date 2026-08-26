# frozen_string_literal: true

module Karafka
  module Csat
    class GchatTriggerService < SyncService
      include ServiceBot::Notifications::CommonNotificationMethods
      include SurveyServiceHelper
      attr_reader :model

      def call
        Rails.logger.info("GchatTriggerService: #{current_account.id} - #{model}")
        return if current_account.gchat_app.blank?

        @survey_host = compute_survey_host(model['transaction_id'])
        return if @survey_host.blank?

        @survey_id = model['survey_id']
        @user_obj = current_account.users.find_by(id: model['external_contact_id'])
        return if @user_obj.nil?
        notify_gchat_channel
      end

      def notify_gchat_channel
        options = { type: user_notification_type(@user_obj) }
        enqueue_job(channel: :service_bot_gchat, job_input: job_params(:ticket_survey, @user_obj), options: options)
        Rails.logger.info("SurveyTrigger:Gchat #{current_account.id} - survey_id: #{@survey_id} : #{options}")
      end

      def id
        @user_obj.id
      end

      def module_options(_config_name, _notify_to)
        {
          survey_id: @survey_id,
          survey_link: full_survey_link(model['survey_link'], @survey_host),
          survey_message: model['message'],
          survey_button_text: @model['button_text'],
          user_id: @user_obj.id,
          user_email: @user_obj.email
        }
      end
    end
  end
end
