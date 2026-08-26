# frozen_string_literal: true
class Solution::KnowledgeCue::SuggestedCuesList
  attr_accessor :suggested_cues_list, :refresh_date, :options, :cues_list_details
  include Solution::KnowledgeCue::ItemHelper

  def initialize(ml_response, options = {})
    @suggested_cues_list = set_cues_list(ml_response[:cues])
    @refresh_date = ml_response[:refresh_date]
    @options = options
  end

  def cues_list_details
    suggested_cues_list.sort_by! { |cue| -cue[:mentions_count] }
    paginate_items(suggested_cues_list)
  end

  private

  def set_cues_list(cues)
    whitelist_keys = [:id, :summary_text, :mentions_count, :is_trending, :is_helpful, :trending_perc, :trending_percentage]
    cues.map { |cue| cue.slice(*whitelist_keys).merge!(is_assigned: false) }
  end
end
