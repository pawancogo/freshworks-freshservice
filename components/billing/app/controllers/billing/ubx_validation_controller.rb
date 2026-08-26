# frozen_string_literal: true
class Billing::UbxValidationController < Billing::ApplicationController
  include ::Ubx::ControllerMethods
  include Helpdesk::Utils::LocaleMethods
  include Metering::Helper
  include ::Billing::Helper::EventsHelper

  skip_around_action :select_shard, only: [:access]
  skip_before_action :api_current_user, only: [:access], raise: false
  skip_before_action :set_current_account, :determine_pod, :accessible?, :valid_subscription?, only: [:access]
  before_action :set_locale, only: [:valid_subscription_change, :valid_non_recurring_addon, :compute_plan_details]
  before_action :transform_plan_id, only: [:valid_subscription_change, :compute_plan_details]
  before_action :validate_params, only: [:auto_recharge]

  def usage
    addon_id = params[:addon_id]
    case addon_id
    when 'fs_orch_pack'
      orch_trans_usage
    when ->(id) { id.include?(Ubx::Constants::FEATURE_ADDON_CBNAME[:connector_app]) }
      connector_app_usage
    when ->(id) { id.include?(Ubx::Constants::FSITIM_ADDON_ID_REGEX) }
      device42_usage
    else
      render '/response', status: :ok
    end
  end

  def auto_recharge
    @addon_config = build_addon_object
    return if @addon_config.nil?

    if @addon_config.save
      render_view(UbxValidationBlueprint, @addon_config, 200, view: :auto_recharge_skeleton)
    else
      Rails.logger.error "Addon Configuration Update Failed: #{@addon_config.errors.full_messages.join(', ')}"
      render_data({message: 'Failed to Update Auto-Recharge'})
    end
  end

  def valid_subscription_change
    validator = Billing::Ubx::SubscriptionChangeValidation.new(params.merge(client_id: forwarded_actor_hash['client_id'], backward_call: backward_call?))
    status = validator.valid? ? :ok : :bad_request
    response = render_response(validator, status)
    Rails.logger.tagged("Valid-Subscription-Change:#{current_account.id}") { Rails.logger.error(response) }
  end

  def compute_plan_details
    cloud_type_changes = Billing::ServiceObjects::CloudTypeChanges.new(params)
    response = if cloud_type_changes.valid?
      render_response(cloud_type_changes.success_response, :ok)
    else
      @json_response = cloud_type_changes.error_response.to_json
      render '/json_response', status: :bad_request
    end
    Rails.logger.tagged("Compute-Plan-Details:#{current_account.id}") { Rails.logger.error(response) }
  end

  def valid_non_recurring_addon
    validator = Billing::Ubx::SubscriptionChange::NonRecurring::AddonValidation.new(params.merge(client_id: forwarded_actor_hash['client_id']))
    status = add_error_message_and_status(validator) if validator.invalid?
    response = render_response(validator, status)
    Rails.logger.info(response)
  end

  # Roles API
  def access
    @response_data = Billing::ServiceObjects::Role.new(params).access?
    render '/response', status: :ok
  end

  private

  def orch_trans_usage
    data = metering_method('orchestration', :usage_detail)
    data[:left_trans] = data[:left_trabs] # fixing typo from old code.
    data.delete(:left_trabs)
    render_view(AddonBlueprint, data, 200, {view: :fs_orch_pack_skeleton})
  end

  def connector_app_usage
    data = { threshold_percentage: AddonConfigConstants::AUTO_RECHARGE_THRESHOLD, packs: AddonConfigConstants::VALID_PACKS }
    data.merge!(addon_config: current_account.addon_configurations&.connector_app_config&.first)
    render_view(AddonBlueprint, data, 200, {view: :connector_app_skeleton})
  end

  def device42_usage
    data = Billing::Service::ItimService.fetch_itim_usage_details
    render_view(AddonBlueprint, data, 200, {view: :itim_pack_skeleton})
  end

  def addon_scoper
    case params[:addon_id]
    when "#{Ubx::Constants::FEATURE_ADDON_CBNAME[:connector_app]}_#{@current_account.currency_name.downcase}"
      @current_account.addon_configurations.connector_app_config.first_or_initialize(
        non_recurring_addon: AddonConfigConstants::NON_RECURRING_ADDONS[:connector_app_tasks]
      )
    else
      render_request_error(:bad_request, 400)
      return nil
    end
  end

  def build_addon_object
    addon = addon_scoper
    return if addon.nil?

    addon.assign_attributes(
      auto_recharge_enabled: params[:autorecharge_enabled],
      recharge_quantity: params[:auto_recharge_value]
    )
    addon
  end

  def render_response(validator, status = :ok)
    render_view(SubscriptionBlueprint, validator, status, { view: action_name.to_sym })
  end

  def add_error_message_and_status(validator)
    if validator.errors[:base].blank? || validator.errors.count > 1
      Rails.logger.tagged("Validation-NonRecurring-Addon:#{current_account.id}") { Rails.logger.error("#{validator.errors.full_messages}") }
      validator.errors.clear
      validator.errors.add(:base, I18n.t('common.something_went_wrong'))
      :bad_request
    else
      :unauthorized
    end
  end

  def validate_params
    render_request_error(:bad_request, 400) and return if @current_account.addons.find_by(name: Subscription::Addon::INTEGRATION_ADDON).blank?
    validator = Billing::Ubx::SubscriptionChange::NonRecurring::AddonValidation.new(params)
    return unless validator.invalid?
    Rails.logger.error(validator.errors.full_messages)
    render_data({ message: validator.errors.full_messages.join(', ') }, status: :bad_request)
  end

  def transform_plan_id
    %i[request current_subscription new_subscription].each do |key|
      next if params.dig(key, :plan_id).blank?

      params[key][:plan_id] = cbv2_to_fs_plan_id(params[key][:plan_id])
    end
  end
end
