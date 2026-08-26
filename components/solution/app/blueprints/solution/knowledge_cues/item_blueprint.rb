# frozen_string_literal: true
class Solution::KnowledgeCues::ItemBlueprint < ApplicationBlueprint
  view :assigned_cues_list do
    include_view :assigned_cues
    field :meta_information do |obj|
      obj.meta_information(obj.accessible_items)
    end
  end

  view :suggested_cues_list_v2 do
    field :cues, name: :suggested_cues
    fields :refresh_date
  end

  view :suggested_cues_list do
    field :cues_list_details, name: :suggested_cues
    field :refresh_date
    field :meta_information do |obj|
      obj.meta_information(obj.suggested_cues_list)
    end
  end

  view :cue_details do
    fields :id, :summary_text, :summary, :mentions_count, :tickets_count
    field :assigned?, name: :is_assigned
    include_view :cue_keywords
    fields :mentions_over_days, :trending_over_days, :feedback
    field :trending_percentage do |cue|
      Account.current.kbase_insights_v2? ? cue.trending_percentage : cue.trending_perc.to_f * 100
    end
    transform Solution::KnowledgeCues::FieldTransformer
    field :association_details, name: :tickets, if: ->(_field_name, _ticket, _options) { User.current.privilege?(:manage_tickets) }
  end

  view :cue_keywords do
    field :keywords_info, name: :keywords
  end

  view :assigned_cues do
    field :cues_list_details, name: :assigned_cues
    field :custom_headers do
      { status_name: Helpdesk::TicketField.customised_labels_for_default_fields[:status] }
    end
  end
end
