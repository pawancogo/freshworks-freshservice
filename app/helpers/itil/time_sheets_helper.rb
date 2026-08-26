module Itil::TimeSheetsHelper
  include Helpdesk::TimeSheetsHelper

  def clear_view_timers_itil(page, timeentry, timeentry_cleared)
    if !timeentry.nil? && !timeentry_cleared.nil? && (timeentry.workable.eql?(timeentry_cleared.workable))
      page.replace "timeentry_#{timeentry_cleared.id}", :partial => "time_entry", :object => timeentry_cleared
    end
  end
end
