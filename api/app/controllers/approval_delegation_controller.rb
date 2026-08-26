# frozen_string_literal: true
class ApprovalDelegationController < ApiApplicationController
  # Skip standard object loading for show action since we want to get the user's delegation
  skip_before_action :load_object, only: [:show, :update, :destroy]
  before_action :set_delegation, only: [:show, :update, :destroy]
  before_action :validate_params, only: [:create, :update]

  # GET /api/_/profile/approval_delegation
  # Fetches the current user's approval delegation details.
  def show
    # @delegation is set in before_action, and nil response is handled there
    render_view(DelegateApprovalBlueprint, @delegation, 200, { root: :delegation })
  end

  # POST /api/_/profile/approval_delegation
  # Creates a new approval delegation for the current user.
  def create
    delegation = current_user.create_delegation(delegator.as_hash)
    render_view(DelegateApprovalBlueprint, delegation, 201, { root: :delegation })
  end

  # PUT /api/_/profile/approval_delegation
  # Updates the existing approval delegation for the current user.
  def update
    # Not found handled in set_delegation
    if @delegation.update(delegator.as_hash)
      render_view(DelegateApprovalBlueprint, @delegation, 200, { root: :delegation })
    else
      render_custom_errors(@delegation)
    end
  end

  # DELETE /api/_/profile/approval_delegation
  # Deletes the current user's approval delegation.
  def destroy
    # Not found handled in set_delegation
    if @delegation.destroy
      head :no_content
    else
      render_custom_errors(@delegation)
    end
  end

  private

  def feature_name
    :delegate_approvals
  end

  def set_delegation
    @delegation = current_user.delegation
    case action_name
    when 'show'
      render_data({ delegation: nil }) and return unless @delegation
    when 'update', 'destroy'
      render_request_error(:item_not_found, :not_found) and return unless @delegation
    end
  end

  # Define the scoper method to provide the base scope for delegation objects
  def scoper
    Itil::Delegation
  end

  def validate_params
    return if delegator.valid?
    render_errors(delegator.errors, delegator.error_options)
  end

  def delegator
    @delegator ||= begin
      permitted_params = params.require(:approval_delegation).permit(:delegatee_id, :start_date, :end_date, :notes)
      ApprovalDelegateDelegator.new(permitted_params.merge(user_id: current_user.id))
    end
  end

  # Override error_response_status to return 422 (unprocessable_entity) for validation errors
  def error_response_status
    :unprocessable_entity  # Always return 422 (unprocessable_entity) for validation errors in this controller
  end
end
