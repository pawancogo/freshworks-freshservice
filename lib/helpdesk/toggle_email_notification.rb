module Helpdesk::ToggleEmailNotification

  def disable_notification(account = current_account)
    EmailNotification.disable_notification(account)
  end

  def disable_user_activation(account = current_account)
    Thread.current["notifications_#{account.id}"] = {EmailNotification::USER_ACTIVATION => {requester_notification: false}, EmailNotification::USER_INVITATION_FRESHID => {requester_notification: false} }
  end

  def enable_notification(account = current_account)
    EmailNotification.enable!(account)
  end
  alias :enable_user_activation :enable_notification

end