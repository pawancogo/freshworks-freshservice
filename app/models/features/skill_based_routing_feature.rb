# frozen_string_literal: true
class SkillBasedRoutingFeature < Features::Feature
  after_commit :create_skill_config, on: :create
  after_commit :destroy_skill_config, :deactivate_assignment_policies, :destroy_skills, on: :destroy
  after_commit :update_account_data_version

  def push_feature_update_to_central(args = {})
    params = collect_properties_v2
    params[:action] = :update
    params[:central_properties].merge!(args)
    send(:push_to_central_v2, params)
  end

  private

  def create_skill_config
    ::Config.skill = { enabled: false, eligible: false, is_migration_done: false, is_computation_done: false }
    Rails.logger.info("Skill config created with default values for account #{account.id}")
  rescue StandardError => e
    Rails.logger.error("Failed to create skill config for account #{Account.current.id}: - #{e.message}")
  end

  def destroy_skill_config
    skill_config = ::Config.skill
    skill_config.destroy!
  rescue StandardError => e
    Rails.logger.error("Failed to destroy skill config for account #{Account.current.id}: - #{e.message}")
  end

  def deactivate_assignment_policies
    SidekiqWorker.enqueue(IntelligentAssignment::PolicyActivationWorker, {active: false})
  end

  def update_account_data_version
    DataVersion::Account.set(account_id: Account.current.id, entity: Helpdesk::TicketField.name)
  end

  def destroy_skills
    SidekiqWorker.enqueue(SkillCore::SkillDestroyWorker, {})
  end
end
