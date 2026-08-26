# frozen_string_literal: true

class UserDelegationController < ApiApplicationController
  skip_before_action :load_object, only: [:show, :update, :destroy]

  def show
    render_response(delegation_service.show)
  end

  def create
    render_response(delegation_service.create, 201)
  end

  def update
    render_response(delegation_service.update)
  end

  def destroy
    delegation_service.destroy ? head(:no_content) : render_response(false)
  end

  private

  def accessible_permit_keys
    return ::User::DELEGATION_ALLOW_PARAMS if create?

    ::User::DELEGATION_UPDATE_ALLOW_PARAMS
  end

  def render_success(resource, status: 200)
    render_view(UserDelegationBlueprint, resource, status, { view: :public_api, root: :delegation })
  end

  def render_response(success, status = 200)
    if success
      render_success(delegation_service.response, status: status)
    else
      render_custom_errors(delegation_service.response, delegation_service.error)
    end
  end

  def delegation_service
    @delegation_service ||= UserDelegationService.new(params: params, current_user: current_user)
  end

  def scoper
    Itil::Delegation
  end

  def feature_name
    :delegate_approvals
  end
end
