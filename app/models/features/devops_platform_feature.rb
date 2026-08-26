# frozen_string_literal: true

class DevopsPlatformFeature < Features::Feature
  include ::ModelUtilitiesConcerns::ValidationErrors

  validate :check_for_itil_module_feature, on: :create
  after_commit :register_devops_service, on: :create
  after_commit :update_devops_account, on: :destroy

  def trigger_post_signup_callbacks
    register_devops_service
  end

  private

  def check_for_itil_module_feature
    errors.add(:base, 'Devops Management can be added only for ITIL modules supported accounts') unless account.features?(:itil_modules)
  end

  def register_devops_service
    DevopsPlatform::Public::AccountService.create
  end

  def update_devops_account
    DevopsPlatform::Public::AccountService.update({ 'status': DevopsPlatform::Public::Constants::ACCOUNT_STATUS[:inactive] })
  end
end
