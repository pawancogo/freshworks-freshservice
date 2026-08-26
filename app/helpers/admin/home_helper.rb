# frozen_string_literal: true

# INFO: Code segregated based on each flag instead of handling inline within a single file itself, for easier cleanup in the future
module Admin::HomeHelper
  def admin_home_invoke_helper_methods
    # New nested layout with new grid items in new ui (New accounts)
    extend "Admin::#{Account.current.mode.camelize}HomeHelper".constantize
  end
end
