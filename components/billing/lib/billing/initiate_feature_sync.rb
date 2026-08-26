# frozen_string_literal: true
class Billing::InitiateFeatureSync
  attr_reader :params
  def initialize(params:, options: {})
    @params = params
    @subscription = options[:subscription]
    @existing_addons = options[:existing_addons]
    @old_subscription = options[:old_subscription]
  end

  def perform
    update_subscription_trials if Account.current.business_agent_addon_trial_feature_enabled? && Account.current.trial_addons_from_cache.exists?
    populate_addons
    populate_features
    adhoc_addon_callbacks
    feature_sync
  end

  private

  def update_subscription_trials
    @trial_addons_cancelled ||= Trial::ServiceObjects::UpdateSubscriptionTrials.new(params: {applicable_plan_addons: applicable_plan_addons }).process
  end

  def populate_addons
    @populate_addons_obj ||= Billing::ServiceObjects::UpdateAddons.new(params: {cb_addon_params: construct_addons, applicable_plan_addons: applicable_plan_addons }).process
  end

  def populate_features
    Saas::SubscriptionActions.new.change_plan(Account.current, @old_subscription, @existing_addons) if feature_sync
  end

  def feature_sync
    plan_id_changed? || addons_changed? || state_trial_active_changed?
  end

  def state_trial_active_changed?
    # If the subscription is in trial and becomes active or if the subscription is active and becomes trial, then return true
    # We do this to update D42 features
    Rails.logger.tagged("state_trial_active_changed-#{Account.current.id}") { Rails.logger.info("Old state-#{@old_subscription&.state} : New State-#{@subscription&.state}") }
    return false if @old_subscription.blank? || @subscription.blank? || @subscription.suspended?
    @subscription.state != @old_subscription.state
  end

  def plan_id_changed?
    @old_subscription.subscription_plan_id != @subscription.subscription_plan_id
  end

  def addons_changed?
    @addons_changed ||= populate_addons[:addons_removed].any? || populate_addons[:addons_added].any?
  end

  def adhoc_addon_callbacks
    log_addons
    {addition: populate_addons[:addons_added] , removal: populate_addons[:addons_removed], updated: populate_addons[:addons_updated]}.each do |k, addons|
      addons.each do |addon|
         addon_id = addon.name.tr(' ', '_').downcase.to_sym
         handler = (Ubx::Constants::ADDONS_HANDLER[:addition_or_removal][addon_id] && k != :updated) ? Ubx::Constants::ADDONS_HANDLER[:addition_or_removal][addon_id] : nil
         next unless (handler_class = Ubx::Constants::ADDONS_HANDLER[k].try(:[], addon_id) || (handler) || Ubx::Constants::ADDONS_HANDLER[:any][addon_id])
         handler_class.call(addon: construct_addons[addon_id.to_s], subscription: @subscription, options: {operation: k, old_subscription: @old_subscription})
       end
    end
  end

  def log_addons
    Rails.logger.tagged("InitiateFeatureSync-populate_addons-#{Account.current.id}") { Rails.logger.info("#{populate_addons.inspect}") }
  end

  def addons_entity
    @addons_entity ||= Subscription::Addon.fetch_addon(addon_ids)
  end

  # For non-billing usecases (e.g. addons_trial), plan_id will be nil and fallback will happen to fetch current plan_name
  def subscription_plan_entity
    params[:plan_id].nil? ? @subscription.subscription_plan : SubscriptionPlan.find_by(name:  SubscriptionPlan::SUBSCRIPTION_PLANS[Billing::Subscription.helpkit_plan[params[:plan_id]].to_sym])
  end

  def applicable_plan_addons
    @applicable_plan_addons ||= @subscription.applicable_addons(addons_entity, subscription_plan_entity)
  end

  def addon_ids
    construct_addons.keys
  end

  # params[:addons] = {"500_packet_v3"=>{:id=>"500_packet_v3", :quantity=>1, :unit_price=>200}, "business_agents"=>{:id=>"business_agents", :quantity=>10, :unit_price=>3900}}
  def construct_addons
    params[:addons] || {}
  end
end
