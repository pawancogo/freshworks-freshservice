# frozen_string_literal: true
class FreddyLegacyFeature < Features::Feature
  include RolesConcern

  after_create :seed_data
  after_destroy :remove_data

  private
  def seed_data
    return if  freddy_legacy_role.present?
    create_role(Helpdesk::Roles::FREDDY_LEGACY_ROLE)
  end

  def remove_data
    RoleDeleteService.new({role_obj: freddy_legacy_role}).call if freddy_legacy_role
    privileges = Helpdesk::Roles::FREDDY_MIGRATION_PRIVILEGES
    remove_privileges_from_custom_roles(privileges, :freddy_co_pilot, true)
  end

  def freddy_legacy_role
    @freddy_legacy_role ||= account.roles.find_by(default: false, name: Itil::RolesConstants::FREDDY_LEGACY_ROLE_NAME)
  end

end
