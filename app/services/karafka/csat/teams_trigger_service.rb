# frozen_string_literal: true

module Karafka
  module Csat
    class TeamsTriggerService < SyncService
      include ServiceBot::Notifications::CommonNotificationMethods
      include SurveyServiceHelper
      attr_reader :model

      def call
        Rails.logger.info("TeamsTriggerService: #{current_account.id} - #{model}")
        return unless current_account.msteams_v2_account?

        @survey_host = compute_survey_host(model['transaction_id'])
        return if @survey_host.blank?

        @survey_id = model['survey_id']
        @user_obj = current_account.users.find_by(id: model['external_contact_id'])
        return if @user_obj.nil?
        notify_msteam_channel
      end

      def notify_msteam_channel
        options = { type: user_notification_type(@user_obj) }
        enqueue_job(channel: :msteams, job_input: job_params(:ticket_survey, @user_obj), options: options)
        Rails.logger.info("SurveyTrigger:MsTeam #{current_account.id} - survey_id: #{@survey_id} : #{options}")
      end

      # @override id() used in notify_ms_teams_dm
      def id
        @user_obj.id
      end

      # @override module_options() used in job_params
      def module_options(_config_name, _notify_to)
        {
          survey_id: @survey_id,
          survey_link: full_survey_link(model['survey_link'], current_account.full_domain),
          survey_portal_link: full_survey_link(model['survey_link'], @survey_host),
          survey_message: MarkdownUtils.html_to_markdown(model['message'], false),
          survey_button_text: @model['button_text'],
          user_id: @user_obj.id,
          user_email:  @user_obj.email
        }
      end
    end
  end
end
