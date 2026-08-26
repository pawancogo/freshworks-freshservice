class Import::Agent < BaseWorker
 sidekiq_options queue: :agent_import

  def perform(args)
    Import::Users::Agent.new(args).import
  end
end