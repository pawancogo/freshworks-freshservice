# frozen_string_literal: true
# This module is included in agents_helper and extended in RoleBlueprint.
module RolesHelper
  MULTI_ENTITY_UI_API_PRIVILEGES = %i(view_entities manage_entities).freeze

  def get_matching_scope(merged_scopes)
    Helpdesk::Roles::PERMISSION_TOKENS_BY_KEY.each_with_object({}) do |(key, _value), matching_scope|
      priv = 2**key
      if (merged_scopes & priv) == priv
        module_name = Helpdesk::Roles::MODULE_SCOPE_MAP.select { |_k, v| v.include? key }.keys[0]
        matching_scope[module_name] = key
      end
    end
  end

  def matching_scopes(role)
    get_matching_scope(role.scopes).transform_values { nil }
  end

  def combined_abilities(role)
    role.abilities + role.report_abilities
  end

  # Roles list/show API: entity privileges are exposed only when multi-entity UI is enabled.
  # When the flag is off, they are omitted from the payload (including for Account Admin).
  def combined_abilities_for_api(role)
    privs = combined_abilities(role)
    return privs if Account.current.multi_entity_ui?

    privs - MULTI_ENTITY_UI_API_PRIVILEGES
  end

  protected

  def load_roles
    # Exclude custom roles when data is retained for addon
    @roles = current_account.features_included?(:custom_roles) ? current_account.roles : current_account.roles.where(default: true)

    @roles = @roles.where.not(role_type: Role::ROLE_TYPES[:admin_and_data])

    @roles.reject { |role| role.privilege?(:manage_account) } unless current_user.privilege?(:manage_account)
    @roles
  end
end
