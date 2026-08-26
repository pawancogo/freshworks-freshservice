module Itil
  class DayPassActivityExport < Itil::ActivityExport
    def activity_data(records=[])
      @records = records
      @all_activities.each do |activity|
        assumed_actor_name = activity[:actor][:name]
        actor_name = activity[:actor][:original_id] ? I18n.t('activities_log.assumed_user', assumed_user: assumed_actor_name, original_user: activity[:actor][:original_name]) : assumed_actor_name
        act_arr = [activity[:timestamp], strip_formula_injection(actor_name), strip_formula_injection(activity[:actor][:email]), activity[:created_at], activity[:action], strip_formula_injection(RailsFullSanitizer.sanitize(activity[:content]))]
        @records << act_arr
      end
    end
  end
end