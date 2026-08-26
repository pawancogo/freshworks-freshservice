# frozen_string_literal: true
Authority::Authorization::PrivilegeList.build do
  manage_customer_satisfaction_surveys do
    resource :'csat/survey_token', visible_to: [:business_agent]
    resource :'csat/survey', visible_to: [:business_agent]
    resource :'csat/survey_trigger', visible_to: [:business_agent]
  end

  view_surveys do
    resource :'csat/survey_token', visible_to: [:business_agent]
    resource :'csat/survey', only: [:index, :search, :show, :count], visible_to: [:business_agent]
  end

  view_change_risk_survey do
    resource :'csat/risk_token'
  end

  create_surveys do
    resource :'csat/survey', only: [:upload_images], visible_to: [:business_agent]
  end

  edit_surveys do
    resource :'csat/survey', visible_to: [:business_agent]
  end

  delete_surveys do
    resource :'csat/survey', visible_to: [:business_agent]
  end

  view_triggers do
    resource :'csat/survey_trigger', only: [:index, :show, :reply_template], visible_to: [:business_agent]
    resource :'survey', only: [:filter_component_source_data, :toggle_agent_survey], visible_to: [:business_agent]
    resource :'csat/survey', only: [:placeholders, :email_embed], visible_to: [:business_agent]
    resource :'search/v2/autocomplete', only: [:requesters], visible_to: [:business_agent]
  end

  create_triggers do
    resource :'csat/survey_trigger', only: [:create], visible_to: [:business_agent]
  end

  edit_triggers do
    resource :'csat/survey_trigger', only: [:update, :quick_assign, :delete_channels, :reorder], visible_to: [:business_agent]
  end

  delete_triggers do
    resource :'csat/survey_trigger', only: [:destroy], visible_to: [:business_agent]
  end
end
