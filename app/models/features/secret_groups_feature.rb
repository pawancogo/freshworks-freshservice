# frozen_string_literal: true
class SecretGroupsFeature < Features::Feature
  include FreshserviceSdk::Msp::Model::Callbacks
  include Reports::Freshvisuals::ConfigPublisher
  # commenting this include to handle it separately for secret groups feature alon
  # include ::AclProFeaturesInAllPlans
  before_destroy :perform_group_related_changes
  before_create_for_account :skip_secret_groups_feature_on_esm_signup, mode: :itsm

  private

  def perform_group_related_changes
    # Handling ACL pro features disabling check
    # TODO: Restricted_Group_Cleanup
    return if account.restricted_groups_for_secondary_workspaces?
    if !account_mode_switch?
      errors.add(:base, I18n.t('itil_downgrade.acl_pro_removal_exception'))
      throw(:abort)
    end
    account.groups.where(restricted: true).find_each do |grp|
      grp.update(restricted: false)
    end
  end

  def skip_secret_groups_feature_on_esm_signup
    # TODO: Restricted_Group_Cleanup
    return if account.restricted_groups_for_secondary_workspaces?
    # need to add condition to check whether the account is created after dec 12
    return if account.msp_enabled? || account.multi_account_msp_enabled? || account.cloned_account?
    errors.add(:base, I18n.t('itil_downgrade.secret_groups_addition_exception'))
    # In rails 5, we need to explicitly throw abort instead of false https://www.bigbinary.com/blog/rails-5-does-not-halt-callback-chain-when-false-is-returned
    throw(:abort)
  end

  def account_mode_switch?
    Thread.current["remove_features_#{account.id}"].present?
  end
end
