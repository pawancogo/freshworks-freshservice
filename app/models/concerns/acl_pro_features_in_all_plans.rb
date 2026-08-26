# frozen_string_literal: true
module AclProFeaturesInAllPlans
  extend ActiveSupport::Concern

  included do
    before_destroy :acl_pro_availability_in_all_plans
  end

  private

  def acl_pro_availability_in_all_plans
    # check while upgrade the feature should not be duplicate
    errors.add(:base, I18n.t('itil_downgrade.acl_pro_removal_exception'))
    throw(:abort)
  end

  def esm_enhancements_enabled?
    true
  end
end
