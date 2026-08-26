module Itil::PermissibleMethods

  def permissible_incidents
    current_account.tickets.permissible(current_user)
  end

  def permissible_problems
      current_account.problems.permissible(current_user)
  end

  def permissible_changes
    current_account.itil_changes.permissible(current_user)
  end

  def permissible_releases
    current_account.releases.permissible(current_user)
  end
  
end