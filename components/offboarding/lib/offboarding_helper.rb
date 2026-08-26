# frozen_string_literal: true
module OffboardingHelper
  def valid_eof_setup?
    render_request_error(:inaccessible_api, 404) if offboarding_form.active_users.blank?
  end

  def can_raise_request?
    if requester_email.blank?
      render_request_error(:missing_requester, 400)
    elsif !(offboarding_form.active? && valid_requester?)
      render_request_error(:access_denied, 403)
    end
  end

  def feature_name
    :offboarding
  end

  private

  def valid_requester?
    @requester = current_account.get_user_for_email(requester_email)
    @requester&.offboarding_user? # returns nil if user missing in system
  end

  def requester_email # Authorizing as offboarding user
    request.headers['X-Run-As-Requester'] || initiator  || current_user.email
  end

  def initiator
    return unless params.dig(cname)&.key?('initiator_id')
    return render_request_error(:missing_initiator_id, 400) if params.dig(cname, 'initiator_id').blank?
    return render_request_error(:invalid_initiator_id_type, 400) unless params.dig(cname, 'initiator_id').is_a?(Integer)
    current_user.admin_tasks ? initiator_email : render_request_error(:access_denied, 403)
  end

  def initiator_email
    current_account.users.find_by(id: params.dig(cname, 'initiator_id'))&.email || render_request_error(:invalid_initiator_id, :not_found, id: params.dig(cname, 'initiator_id'))
  end

  def offboarding_form
    @ofb_form ||= current_account.employee_offboarding_form
  end

  def asset_form
    @ofb_asset_form ||= current_account.offboarding_asset_form
  end
end
