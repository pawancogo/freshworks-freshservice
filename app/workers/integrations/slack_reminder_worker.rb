class Integrations::SlackReminderWorker < BaseWorker

  sidekiq_options queue: :slack_integration
  def perform(args)
    Itil::Notifier.integration_activation({:app => "slack".freeze, :team_id => args[:team_id], :subject => "Reminder: Connect Freshservice to Slack".freeze})
  end
end
