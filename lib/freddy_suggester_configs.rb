# frozen_string_literal: true
class FreddySuggesterConfigs
  def initialize(params:)
    @params = params
  end

  def update
    update_ticket_field_suggester_config if @params.key?(:ticket_field_suggester)
    update_similar_incident_config if @params.key?(:similar_incident_suggester)
    dispatch_central_suggester_update_event if should_dispatch_central_update?
  end

  def update_ticket_field_suggester_config
    if Account.current.tfs_unification?
      config = Config.ml_tfs_config
      if config.nil?
        Freddy::Central::TicketFieldSuggesterHelper.new.activate_tfs_fields
      else
        config['enabled'] = @params[:ticket_field_suggester]
        Config.ml_tfs = config
      end
    else
      ticket_field_suggester_config = FreddyConfigs::ticket_field_suggester_config
      ticket_field_suggester_config['enabled'] = @params[:ticket_field_suggester]
      Config.ml_tfs = ticket_field_suggester_config
    end
  end

  def update_similar_incident_config
    predictive_intelligence_config = FreddyConfigs::predictive_intelligence_config
    predictive_intelligence_config['ticket_response_suggestion'] ||= {}
    predictive_intelligence_config['ticket_response_suggestion']['similar_incidents'] ||= {}
    predictive_intelligence_config['ticket_response_suggestion']['similar_incidents']['state'] = @params[:similar_incident_suggester]
    predictive_intelligence_config['ticket_response_suggestion']['similar_incidents']['geo_limitation_consent'] = true if Account.current.ai_copilot_sts_geo_slider? && @params[:similar_incident_suggester]
    Config.predictive_intelligence = predictive_intelligence_config
  end

  def dispatch_central_suggester_update_event
    Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_update(params: @params)
  end

  def should_dispatch_central_update?
    @params.key?(:similar_incident_suggester) || @params.key?(:ticket_field_suggester)
  end
end
