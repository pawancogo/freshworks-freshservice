# frozen_string_literal: true
module ServiceBot::Msteams::TemplateValues::Common
  HYBRID = 'hybrid'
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

  def query_text
    @params[:query_text]
  end

  def ask_feedback?
    level_one?
  end
end
