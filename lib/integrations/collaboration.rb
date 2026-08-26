# frozen_string_literal: true
class Integrations::Collaboration
  include Integrations::Constants

  def remove_all_collaborations(installed_app)
    installed_app.account.collabs.where(channel: (installed_app.name == 'msteams') ? ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL : ServiceBot::Collaboration::Constants::SLACK_TOOL).destroy_all
    installed_app.account.meetings.where(channel: ServiceBot::Collaboration::Constants::MS_TEAMS_TOOL).destroy_all if installed_app.name.eql?('msteams')
  end
end
