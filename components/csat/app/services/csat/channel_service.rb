# frozen_string_literal: true

module Csat
  class ChannelService < ::ApplicationService
    include SurveyServHelper
    include ChannelServiceHelper

    attr_reader :action, :request_params, :account_id, :email_channel_info

    def initialize(action:, params: {})
      @action = action
      @account_id = current_account.id
      set_current_workspace(params['workspace_id']) unless action.eql?(Constants::HTTP_DELETE)
      @request_params = params.merge({ skip_user_privilege: true })
      @email_channel_info = request_params['channel_params']&.delete('email_channel_info')
    end

    def call
      process_channels
    end

    private

    def process_channels
      return { success: false } if request_params['survey_id'].blank? || request_params['channels'].empty?
      request_params['channels'].each do |channel_hash|
        custom_action = channel_hash['action'] || action
        case custom_action
        when Constants::TRANSACTION_CREATE
          process_custom_channel(channel_hash, request_params['channel_params'])
          process_channel(channel_hash, Constants::ACTIVATE)
        when Constants::UPDATE
          process_channel(channel_hash)
          # Activate should be called after update channel since mandatory fields to activate will be set during update.
          if current_survey_trigger.active?
            # Collector should be paused before activating, else activate will fail and latest property will not be updated in the active collector.
            process_channel(channel_hash, Constants::PAUSE)
            process_channel(channel_hash, Constants::ACTIVATE)
          end
        when Constants::ACTIVATE
          process_channel(channel_hash, Constants::ACTIVATE)
        when Constants::PAUSE
          process_channel(channel_hash, Constants::PAUSE)
        when Constants::SCHEDULED_CREATE
          process_custom_channel(channel_hash, request_params['channel_params'].merge(scheduled_email_default_content))
          process_channel(channel_hash, Constants::PAUSE)
        else
          process_channel(channel_hash, action) if channel_hash['id'].present?
        end
      end
    end

    def current_survey_trigger
      @current_survey_trigger ||= Workspace.current.survey_triggers.find(request_params['survey_trigger_id'])
    end

    def scheduled_email_default_content
      {
        channel_info: {
          email_channel_info: {
            subject: 'Rate your support experience',
            email_body: '<p>Hi {{contact.name}},</p><br><p>Your feedback matters! Please take a moment to rate your recent support experience.</p>'
          }
        }
      }
    end
  end
end
