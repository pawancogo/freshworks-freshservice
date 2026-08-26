# frozen_string_literal: true

class ExecutiveInsightsRoleCreationWorker < BaseWorker
  sidekiq_options queue: :signup, retry: 3

  def perform(_args)
    Rails.logger.info("Starting Executive Insights role creation for account #{Account.current.id}")

    return unless should_create_role?
    return if role_already_exists?

    create_executive_insights_role
  rescue StandardError => e
    Rails.logger.error("Failed to create Executive Insights role for account #{Account.current.id}: #{e.message}")
    NewRelic::Agent.notice_error(e, {
      description: "Executive Insights role creation failed for account #{Account.current.id}"
    })
  end

  private

  def should_create_role?
    unless Account.current.er_executive_role?
      Rails.logger.info("Executive Insights role flag is disabled for account #{Account.current.id} - skipping creation")
      return false
    end

    unless Account.current.features_included?(:executive_insights_role)
      Rails.logger.info("Executive Insights role feature is not enabled for account #{Account.current.id} - skipping creation")
      return false
    end

    true
  end

  def role_already_exists?
    if Account.current.roles.exists?(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true)
      Rails.logger.info("Executive Insights role already exists for account #{Account.current.id}")
      true
    else
      false
    end
  end

  def create_executive_insights_role
    role_definition = find_role_definition

    if role_definition.nil?
      Rails.logger.error('Executive Insights role definition not found')
      return
    end

    unless valid_role_definition?(role_definition)
      Rails.logger.error('Invalid role definition for Executive Insights role')
      return
    end

    role_params = build_role_params(role_definition)
    role_obj = ::Role.new(role_params)
    role = RoleCreateService.new({ role_params: role_params, role_obj: role_obj }).call

    log_creation_result(role, role_obj)
  end

  def find_role_definition
    Helpdesk::Roles::GENERIC_SIGNUP_ITSM_ROLES.find do |r|
      r[0] == Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME
    end
  end

  def valid_role_definition?(role_definition)
    role_definition.is_a?(Array) &&
      role_definition.size == 5 &&
      role_definition[0].present? &&
      role_definition[1].is_a?(Array) &&
      role_definition[2].present? &&
      role_definition[3].is_a?(Array) &&
      role_definition[4].present?
  end

  def build_role_params(role_definition)
    privileges = build_privileges(role_definition)

    {
      account_id: Account.current.id,
      name: role_definition[0],
      default: true,
      privilege_list: privileges,
      description: role_definition[2],
      modules_scope: build_modules_scope(privileges),
      role_type: role_definition[4]
    }
  end

  def build_privileges(role_definition)
    privileges = role_definition[1].dup
    privileges << :view_itil_advanced_reports if role_definition[3].any? && !privileges.include?(:view_itil_advanced_reports)
    privileges
  end

  def build_modules_scope(privileges)
    Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.select { |permission, _| privileges.include?(permission) }
  end

  def log_creation_result(role, role_obj)
    if role.present?
      Rails.logger.info("Successfully created Executive Insights role for account #{Account.current.id} with ID: #{role.id}")
    else
      error_messages = role_obj.errors.full_messages.join(', ')
      Rails.logger.error("Failed to create Executive Insights role: #{error_messages}")
    end
  end
end
