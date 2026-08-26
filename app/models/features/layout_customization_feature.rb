class LayoutCustomizationFeature < Features::Feature

  include FeatureDependents

  after_commit :migrate_to_designer, on: :create
  after_commit :migrate_to_legacy, on: :destroy

  private

  def migrate_to_designer
    return if pc_disabled_or_no_current_version || account.new_signup?
    current_version.content = { template: { preferences: portal_template['preferences'] } }
    current_version.save
  rescue StandardError => error
    log_error(error)
  end

  def migrate_to_legacy
    return if pc_disabled_or_no_current_version
    preferences = current_version.preferences
    portal_template.preferences = preferences
    portal_template.save
  rescue StandardError => error
    log_error(error)
  end

  def portal_template
    account.main_portal.template
  end

  def pc_disabled_or_no_current_version
    !account.portal_designer? || current_version.blank?
  end

  def log_error(error)
    Rails.logger.error("Error while migrating from Portal Designer to Legacy Customization: #{error.message}")
  end

  def current_version
    @_current_version ||= account.main_portal.current_version
  end
end
