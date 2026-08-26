# frozen_string_literal: true
module Support::ApprovalsHelper
  include SupportSortFilterUtil
  def approval_list_filter
    f_list = [:pending, :historic].map do |view_type|
                [ t("helpdesk.tickets.views.my_#{view_type}_approvals"),
                 pending_support_approvals_path(approval_filter: view_type),
                 (@current_filter == view_type)]
              end
    dropdown_menu(f_list, get_toolbar_link_options('approval'.freeze))
  end
end
