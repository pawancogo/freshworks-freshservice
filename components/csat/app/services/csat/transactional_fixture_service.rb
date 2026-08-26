# frozen_string_literal: true

module Csat
  class TransactionalFixtureService < ::ApplicationService
    include SurveyServHelper
    include FixtureHelper
    include TransactionalFixtureHelper
    attr_reader :account_id, :params

    def initialize(params: {})
      @params = params
    end

    def call
      Account.current.workspaces_from_cache_by_display_ids[params[:workspace_id]].make_current
      Account.current.system_user_from_cache.make_current
      seed_transactional_surveys
    end

    private

    def seed_transactional_surveys
      # survey create
      survey = Csat::SurveySandboxService.call(action: :create, params: { survey: employee_satisfaction_survey})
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

      seed_transactional_trigger(survey)
    end

    def seed_transactional_trigger(survey)
      SurveyTrigger.seed(:account_id, :name) do |survey_trigger|
        survey_trigger.account_id = Account.current.id
        survey_trigger.name = WorkspaceStrategies::Helpers::SurveyHelper.fetch('default_trigger_name')
        survey_trigger.trigger_type = SurveyTrigger.trigger_types['transactional']
        set_channels(survey_trigger)
        set_survey_info(survey_trigger, survey)
        survey_trigger.event = { 'name': 'status', 'from': '--', 'to': Ticket::TicketField::TicketStatus::RESOLVED }
        survey_trigger.audience = %w(requester)
        survey_trigger.config = { 'condition_data': {} }
      end
    end

    def set_channels(survey_trigger)
      survey_trigger.channels = [
        { 'type' => Constants::EMAIL_CHANNEL, 'action' => Constants::TRANSACTION_CREATE },
        { 'type' => Constants::PORTAL_CHANNEL, 'portal_content': Constants::DEFAULT_PORTAL_CONTENT, 'button_placeholder_content': Constants::DEFAULT_PORTAL_BUTTON_NAME }
      ]
    end
  end
end
