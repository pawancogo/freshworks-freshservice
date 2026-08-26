# frozen_string_literal: true
module ServiceBot::TemplateValues::Common
  HYBRID = 'hybrid'
  SUGGESTION_COUNT = 3
  def hybrid_type?
    freddy_response[:intent_type].eql? HYBRID
  end

  def level_one?
    return @_level_one if defined?(@_level_one)
    @_level_one = (intent_preferences[:solution_articles_enabled] && intent_preferences[:service_items_enabled])
  end

  def intent_preferences
    @_intent_preferences ||= @params[:channel_context][:intent_preferences]
  end

  def ask_feedback?
    level_one?
  end
end
