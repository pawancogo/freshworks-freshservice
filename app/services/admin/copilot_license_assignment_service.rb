# frozen_string_literal: true

module Admin
  class CopilotLicenseAssignmentService
    REDIS_TTL = 24.hours.to_i

    attr_reader :account, :job_id, :agent_ids, :current_user

    def initialize(account:, job_id:, agent_ids:, current_user:)
      @account = account
      @job_id = job_id
      @agent_ids = agent_ids
      @current_user = current_user
      initialize_assignment_state
    end

    def call
      return handle_copilot_role_missing unless copilot_role
      process_agents
      notify_admins
    rescue => e
      handle_error(e)
      raise
    end

    private

    def process_agents
      (agent_ids - @processed_agent_ids).each do |agent_id|
        process_agent(agent_id)
      end
    end

    def process_agent(agent_id)
      agent = account.agents.find_by(id: agent_id)
      return handle_missing_agent(agent_id) unless agent
      return handle_current_user_assignment(agent_id, agent) if current_user_agent?(agent)
      return handle_agent_with_existing_role(agent_id, agent) if agent_has_copilot_role?(agent)

      process_agent_assignment(agent_id, agent)
    end

    def handle_missing_agent(agent_id)
      mark_assignment_processed(agent_id)
      increment_assignment_failure
      Rails.logger.warn "[CopilotLicenseAssignmentService] Agent not found - agent_id: #{agent_id}, job_id: #{job_id}"
    end

    def handle_current_user_assignment(agent_id, agent)
      mark_assignment_processed(agent_id)
      increment_assignment_failure
      Rails.logger.warn "[CopilotLicenseAssignmentService] Cannot assign license to current user - agent_id: #{agent_id}, user_id: #{current_user&.id}, job_id: #{job_id}"
    end

    def handle_agent_with_existing_role(agent_id, agent)
      mark_assignment_processed(agent_id)
      @processed_agent_ids << agent_id
      increment_assignment_failure
      Rails.logger.warn "[CopilotLicenseAssignmentService] Agent already has copilot license - agent_id: #{agent_id}, job_id: #{job_id}"
    end

    def process_agent_assignment(agent_id, agent)
      result = assign_copilot_to_agent(agent)
      mark_assignment_processed(agent_id)

      if result[:success]
        handle_successful_assignment(agent_id, agent)
      else
        handle_failed_assignment(agent_id, result[:error])
      end
    end

    def handle_successful_assignment(agent_id, agent)
      @processed_agent_ids << agent_id
      increment_assignment_success
      send_copilot_access_email_for_agent(agent)
    end

    def handle_failed_assignment(agent_id, error_message)
      increment_assignment_failure
      Rails.logger.warn "[CopilotLicenseAssignmentService] License assignment failed - agent_id: #{agent_id}, error: #{error_message}, job_id: #{job_id}"
    end

    def assign_copilot_to_agent(agent)
      return { success: false, error: 'Agent or user not found' } unless agent&.user

      user = agent.user
      role_hash = {
        role_id: copilot_role.id,
        scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
        group_id: nil,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      }

      result = ServiceObjects::RoleAssignment::Create.new({
        role_hash: role_hash,
        user_obj: user
      }).call

      if result.nil?
        { success: false, error: 'Failed to assign copilot role' }
      else
        update_workspace_privilege(user, role_hash[:workspace_id], agent)
        { success: true }
      end
    rescue => e
      Rails.logger.error "[CopilotLicenseAssignmentService] Error assigning copilot to agent #{agent.id}: #{e.message}"
      { success: false, error: e.message }
    end

    def notify_admins
      Admin::AdminLicenseNotificationWorker.perform_async(
        account_id: account.id,
        job_id: job_id,
        status: :completed.to_s,
        current_user_id: current_user&.id
      )
    rescue => e
      Rails.logger.error "[CopilotLicenseAssignmentService] Error triggering admin notification - job_id=#{job_id}, account_id=#{account.id}, error=#{e.message}"
    end

    def handle_copilot_role_missing
      agent_ids.each do |agent_id|
        handle_failed_assignment(agent_id, 'Copilot role not found')
      end
      notify_admins
    end

    def handle_error(error)
      @error = error.message
      Rails.logger.error "CopilotLicenseAssignmentService error: #{@error}"
    end

    def initialize_assignment_state
      # Initialize Redis counters (ensure they exist with TTL)
      %w[success failure].each do |key|
        BaseRedis.set_key("#{redis_key}:#{key}", 0) unless BaseRedis.key_exists?("#{redis_key}:#{key}")
        BaseRedis.set_expiry("#{redis_key}:#{key}", REDIS_TTL)
      end

      # Load previous state from Redis (for job resumption)
      @processed_agent_ids = (BaseRedis.smembers("#{redis_key}:processed") || []).map(&:to_i)
    end

    def send_copilot_access_email_for_agent(agent)
      return unless agent
      account.make_current unless Account.current&.id == account.id
      UserNotifier.send_with_sidekiq(:copilot_access_granted, agent)
    rescue => e
      Rails.logger.error "[CopilotLicenseAssignmentService] Error sending copilot access email for agent #{agent&.id}: #{e.message}"
    end

    # Redis tracking methods
    def redis_key
      @redis_key ||= Redis::RedisKeys::BULK_LICENSE_ASSIGNMENT % { account_id: account.id, job_id: job_id }
    end

    def mark_assignment_processed(agent_id)
      BaseRedis.sadd("#{redis_key}:processed", [agent_id.to_s], REDIS_TTL)
    end

    def increment_assignment_success
      BaseRedis.incr_key("#{redis_key}:success")
      BaseRedis.set_expiry("#{redis_key}:success", REDIS_TTL)
    end

    def increment_assignment_failure
      BaseRedis.incr_key("#{redis_key}:failure")
      BaseRedis.set_expiry("#{redis_key}:failure", REDIS_TTL)
    end

    def update_workspace_privilege(user, workspace_id, agent)
      workspace_priv = user.workspace_privileges.find_or_initialize_by(workspace_id: workspace_id)
      workspace_priv.populate_matching_scopes
      agent_role_ids_in_ws = user.user_roles.where(workspace_id: workspace_id).pluck(:role_id).compact
      workspace_priv.promote_or_demote_ws_manager(agent, agent_role_ids_in_ws, workspace_priv)
      workspace_priv.save!
    rescue => e
      Rails.logger.error "[CopilotLicenseAssignmentService] Error updating WorkspacePrivilege - user_id: #{user.id}, workspace_id: #{workspace_id}, error: #{e.message}"
    end

    # Role management methods
    def copilot_role
      @copilot_role ||= account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME)
    end

    def current_user_agent?(agent)
      return false unless current_user&.id && agent&.user_id
      current_user.id == agent.user_id
    end

    def agent_has_copilot_role?(agent)
      return false unless agent&.user
      agent.user.user_roles.includes(:role).exclude_archived_ws.any? { |ur| ur.role&.co_pilot_abilities? }
    end
  end
end
