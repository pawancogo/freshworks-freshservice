# frozen_string_literal: true

class ExecutiveInsightsRoleDowngradeWorker < BaseWorker
  sidekiq_options queue: :signup, retry: 3

  def perform(_args)
    Rails.logger.info("Starting Executive Insights role removal for account #{Account.current.id}")

    if Account.current.features_included?(:executive_insights_role)
      Rails.logger.info("Executive Insights role feature is still enabled for account #{Account.current.id} - skipping removal")
      return
    end

    role = find_executive_insights_role

    return if role.blank?

    remove_role(role)
  rescue StandardError => e
    Rails.logger.error("Failed to remove Executive Insights role for account #{Account.current.id}: #{e.message}")
    NewRelic::Agent.notice_error(e, {
      description: "Executive Insights role removal failed for account #{Account.current.id}"
    })
  end

  private

  def find_executive_insights_role
    role = Account.current.roles.find_by(
      name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME,
      default: true
    )

    Rails.logger.info("Executive Insights role not found for account #{Account.current.id} - nothing to remove") if role.blank?

    role
  end

  def remove_role(role)
    user_count = UserRole.where(role_id: role.id).count
    Rails.logger.info("Found #{user_count} user(s) assigned to Executive Insights role")

    result = ServiceObjects::Role::Delete.new({ role_obj: role }).call

    if result
      Rails.logger.info("Successfully removed Executive Insights role for account #{Account.current.id}")
    else
      error_messages = role.errors.full_messages.join(', ')
      Rails.logger.error("Failed to remove Executive Insights role: #{error_messages}")
    end
  end
end
