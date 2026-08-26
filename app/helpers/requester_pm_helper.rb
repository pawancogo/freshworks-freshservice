# frozen_string_literal: true
# Please include this for all requester pm accessing controllers
module RequesterPmHelper
  def check_privilege
    access_denied and return if(current_user.nil? || (current_user.customer? && !current_user.requester_with_pm_access?) || !allowed_to_access?)
  end

  def allowed_to_access?
    return false unless ABILITIES.key?(resource)
    privilege_to_access?
  end

  private

  # rubocop:disable Metrics/AbcSize
  def privilege_to_access?
    ABILITIES[resource].each do |privilege|
      if [:all, action].include? privilege.action
        helpdesk_req_by_pm_requester = current_user.requester_with_pm_access?
        if current_user.privilege?(privilege.name, privilege.load_object(current_account, params)) || helpdesk_req_by_pm_requester ||
            (privilege.check_owns_object && current_user.owns_object?(privilege.load_object(current_account, params)))
          return true
        end
      end
    end
    false
  end
  # rubocop:enable Metrics/AbcSize
end
