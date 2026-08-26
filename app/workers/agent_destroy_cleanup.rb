# frozen_string_literal: true

class AgentDestroyCleanup < BaseWorker

  sidekiq_options queue: :agent_destroy_cleanup

  def perform(args)
    begin
      args.symbolize_keys!
      set_current_user args
      service_obj = ServiceObjects::User::AgentCleanupMethod.new(args)
      service_obj.destroy_cleanups
    rescue => e
      Rails.logger.info "Agent Destroy Cleanup failed for user_id #{args[:user_id]} & account_id #{Account.current.id} due to : #{e.message}"
      NewRelic::Agent.notice_error(e)
    end
  end

end