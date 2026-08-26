# frozen_string_literal: true
class EsignUsageFeature < Features::Feature
  include Reports::Freshvisuals::ConfigPublisher
  after_create :reset_esign_credits, if: -> { account_upgrade? }
  after_destroy :reset_esign_credits

  def trigger_post_signup_callbacks
    set_esign_metering_redis
  end

  private

  def account_upgrade?
    !Thread.current["plan_change_#{account.id}"].nil?
  end

  def reset_esign_credits
    Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, 0, 0)
    Metering::Helper.metering_method(:e_signature, :update_trans_count, :e_signature_used_transaction_count, 0, 0)
  end

  def set_esign_metering_redis
    plan_name = account.subscription.subscription_plan.name.downcase.camelcase.to_sym
    free_transaction = Metering::Constants::E_SIGNATURE_FREE_UNIT[plan_name]
    Metering::Helper.metering_method(:e_signature, :update_trans_count, :total_transaction, free_transaction, 0)
    Metering::Helper.metering_method(:e_signature, :update_trans_count, :e_signature_used_transaction_count, 0, 0)
  end
end
