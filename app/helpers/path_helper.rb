# frozen_string_literal: true

module PathHelper
  def dashboard_path
    ember_dashboard_path
  end

  def ember_dashboard_path
    Ember::PathConstants::DASHBOARD_PATH
  end

  def ember_dkim_path
    Ember::PathConstants::DKIM_PATH
  end

  def freddy_path
    Ember::PathConstants::FREDDY_PATH
  end

  def ai_agents_path
    Ember::PathConstants::AI_AGENTS_PATH
  end
end
