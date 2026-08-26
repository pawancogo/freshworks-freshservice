# frozen_string_literal: true

module Csat
  class ScheduledFixtureService < ::ApplicationService
    include SurveyServHelper
    include FixtureHelper
    include ScheduledFixtureHelper
    attr_reader :account_id, :params

    def initialize(params: {})
      @params = params
    end

    def call
      Account.current.workspaces_from_cache_by_display_ids[params[:workspace_id]].make_current
      Account.current.system_user_from_cache.make_current
      seed_scheduled_surveys
    end

    private

    def seed_scheduled_surveys
      # survey create
      survey = Csat::SurveySandboxService.call(action: :create, params: { survey: nps_survey })
      return if survey.key?(:success)

      # although consumer creates instance configuration, it'll be too late,
      # trigger might be created without survey dependency, hence create it right after survey creation.
      survey_object = ::Dynamic::Csat::Survey.new(id: survey['id'], config: survey)
      survey_object.populate_configuration

      upload_survey_images(survey['id'])  # upload survey logo and fav icon image

      upload_survey_thank_you_image(survey)

      # activate survey
      response = Csat::SurveySandboxService.call(action: :activate, params: { survey_id: survey['id'] })
      return if response.key?(:success)

      seed_scheduled_trigger(survey)
    end

    def seed_scheduled_trigger(survey)
      SurveyTrigger.seed(:account_id, :name) do |survey_trigger|
        survey_trigger.account_id = Account.current.id
        survey_trigger.name = "#{Constants::DEFAULT_SCHEDULED_TRIGGER_NAME} (#{Workspace.current.name})"
        survey_trigger.trigger_type = SurveyTrigger.trigger_types['scheduled']
        survey_trigger.channels = [ { 'type' => Constants::EMAIL_CHANNEL, 'action' => Constants::SCHEDULED_CREATE } ]
        set_schedule_config(survey_trigger)
        set_survey_info(survey_trigger, survey)
      end
    end

    def set_schedule_config(survey_trigger)
      survey_trigger.event = 'quarter'
      survey_trigger.audience = 'requesters'
      survey_trigger.config = {
        'condition_data': {},
        'schedule' => {
          'start_date' => (Time.zone.today + 3.months).beginning_of_quarter.to_time.in_time_zone.iso8601,
          'interval' => '3',
          'frequency' => 'months',
          'schedule_time' => Time.zone.now.strftime('%H:%M'),
          'month_occurrence' => '1'
        }
      }
    end
  end
end
