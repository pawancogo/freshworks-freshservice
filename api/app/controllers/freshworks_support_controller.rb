# frozen_string_literal: true
class FreshworksSupportController < ApiApplicationController
  before_action :block_if_freshworks_support_agent
  def create
    if @item.save
      render_view(FreshworksSupportBlueprint, @item, 201, {view: :public_api, root: :freshworks_support})
    else
      render_errors(@item.errors)
    end
  end

  def update
    if @item.update(params[cname])
      render_view(FreshworksSupportBlueprint, @item, 200, {view: :public_api, root: :freshworks_support})
    else
      render_errors(@item.errors)
    end
  end

  def show
    render_view(FreshworksSupportBlueprint, @item, 200, {view: :public_api, root: :freshworks_support})
  end

  def requires_feature(feature_name)
    render_request_error(:require_feature, 403, feature: feature_name) unless current_account.er_fw_support_mode?
  end

  private

  def feature_name
    :er_fw_support_mode
  end

  def accessible_permit_keys
    [:access_end_date, :account_wide_role_ids, :workspace_ids, :workspace_wide_role_ids, :active]
  end

  def validate_params
    fw_support = FreshworksSupportValidation.new(params[cname])
    render_custom_errors(fw_support, true) unless fw_support.valid?(action)
  end

  def sanitize_params
    fw_support = FreshworksSupportDelegator.new(params[cname])
    render_custom_errors(fw_support, true) unless fw_support.valid?(action)
  end

  def before_build_object
    render_request_error(:freshworks_access_already_exists, 400) if fetch_freshworks_support.present?
  end

  def load_object
    @item = fetch_freshworks_support
    log_and_render_404 unless @item
  end

  def build_object
    @item = current_account.build_freshworks_support(params[cname])
  end

  def block_if_freshworks_support_agent
    render_request_error(:freshworks_agent_not_permitted, 400) if User.current.agent.freshworks_support_agent?
  end

  def fetch_freshworks_support
    @freshworks_support ||= current_account.freshworks_support
  end
end
