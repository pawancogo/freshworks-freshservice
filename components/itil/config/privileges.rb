# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # ************** TIMESHEET **************************

  view_time_entries do
    resource :"itil/time_sheet", :only => [:new, :create, :index, :show], visible_to: [:business_agent]
  end

  edit_time_entries do
    resource :"itil/time_sheet", :only => [:edit, :update, :toggle_timer, :destroy, :module_status_list], :owned_by =>
      { :scoper => :time_sheets, check_owns_object: true }, visible_to: [:business_agent]
  end

end
