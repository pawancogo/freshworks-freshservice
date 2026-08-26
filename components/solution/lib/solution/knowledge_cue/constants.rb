# frozen_string_literal: true
module Solution::KnowledgeCue::Constants
  FREDDY_TICKET_IDENTIFIER = 'fs-ticket::'
  ITEMS_PER_PAGE = 10
  DEFAULT_PAGE = 1
  SHOW_QUERY_PARAMS = %w(page assigned only_keywords include).freeze
  CUE_FEEDBACK_FIELDS = %w(user_id is_helpful message).freeze
  CUE_FEEDBACK_DETAILS = %i(is_helpful message).freeze
  CUE_ASSIGN_FIELDS = %w(group_id responder_id workspace_id description_html summary_text)
  CUE_SUBJECT = 'Knowledge Insight Reported: %{summary_text}'
  CUE_ID_PLACEHOLDER = '%{CUE_SNAPSHOT_ID}'
  ARTICLES_SEARCH_CONTEXT = :solutions_global_search
  ARITCLES_RESULT_SIZE = 10

  SUGGESTED_CUES = {
    v1: 'api/kb_insights/v1/cues?account_id=%{account_id}',
    v2: 'api/v2/kbinsights/cues?page=%{page}&limit=%{limit}'
  }.freeze

  ASSIGNED_CUES = {
    v1: 'api/kb_insights/v1/cue_snapshots?account_id=%{account_id}',
    v2: 'api/v2/kbinsights/cue-snapshots?page=%{page}&limit=%{limit}'
  }.freeze

  SUGGESTED_CUE_DETAILS = {
    v1: 'api/kb_insights/v1/cues/%{cue_id}?account_id=%{account_id}',
    v2: 'api/v2/kbinsights/cues/%{cue_id}'
  }.freeze

  ASSIGNED_CUE_DETAILS = {
    v1: 'api/kb_insights/v1/cue_snapshots/%{cue_id}?account_id=%{account_id}',
    v2: 'api/v2/kbinsights/cue-snapshots/%{cue_id}'
  }.freeze

  FEEDBACK = {
    v1: 'api/kb_insights/v1/cues/%{cue_id}/feedback',
    v2: 'api/v2/kbinsights/cues/%{cue_id}/feedback'
  }.freeze

  CUE_ASSIGN = {
    v1: 'api/kb_insights/v1/cues/%{cue_id}/assign',
    v2: 'api/v2/kbinsights/cues/%{cue_id}/assign'
  }.freeze
end
