# frozen_string_literal: true
module ServiceBot::ExperienceHandler::Slack::HomeTabMetadata
  include ServiceBot::ExperienceHandler::Slack::ModalStateHelper

  def home_tab_request?
    preserved_context['is_home_tab']
  end

  def page
    preserved_context['page']
  end
end
