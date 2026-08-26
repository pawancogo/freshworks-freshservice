# frozen_string_literal: true
# When SLA gets planned for ember, this shall be removed too
class Helpdesk::OlaPoliciesController < Admin::AdminController
  before_action :deny_access_upon_erm_disablement, unless: -> { validate_feature }
  verify_workspace_access! mod: :ola_policies
  before_action only: [:new] do |c|
    c.requires_feature :customer_olas
  end

  def new
    respond_to do |format|
      format.html # index.html.erb
    end
  end

  def edit
    respond_to do |format|
      format.html { render template: '/helpdesk/ola_policies/new' }
    end
  end

  private

  def deny_access_upon_erm_disablement
    flash[:notice] = I18n.t(:'flash.general.access_denied')
    redirect_to send(Helpdesk::ACCESS_DENIED_ROUTE)
  end

  def validate_feature
    return true unless action.eql?(:new)
    return true unless CommonConstants::ITIL_MODULES.include?(params[:parent_entity]&.to_sym)
    Workspace.current.itil_enabled?
  end
end
