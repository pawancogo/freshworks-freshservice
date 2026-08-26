# frozen_string_literal: true

class ExportAgents < BaseWorker
  include Helpdesk::Utils::LocaleMethods
  sidekiq_options queue: :export_agents, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

  def perform(args)
    set_current_user(args)
    set_locale
    agent_export = Export::Agent.new(args[:csv_hash], args[:portal_url])
    agent_export.export_data(args[:all_agents], args[:client_ip])
  end
end
