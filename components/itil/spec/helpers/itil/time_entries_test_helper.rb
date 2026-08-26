# frozen_string_literal: true

module Itil::TimeEntriesTestHelper
  def create_time_sheet(options = {})
    time_entry = FactoryBot.build(:itil_time_sheet, user_id: options[:agent_id] || @agent.id,
                                   workable_id: options[:id] || send(options[:module]).id,
                                   workable_type: send(options[:module]).class.name,
                                   account_id: @account.id,
                                   timer_running: options.key?(:timer_running) ? options[:timer_running] : options[:time_spent].blank?,
                                   time_spent: options[:time_spent] || 0,
                                   executed_at: options[:executed_at] || Time.zone.now.to_s,
                                   billable: options.key?(:billable) ? options[:billable] : true,
                                   note: Faker::Lorem.sentence)
    time_entry.save
    time_entry.reload
  end

  def time_entry_pattern(expected_output = {}, time_entry)
    {
      "time_entry":
      {
       id: time_entry.id,
       created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
       updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
       start_time: expected_output[:start_time] || time_entry.start_time.utc.iso8601,
       timer_running: (expected_output[:timer_running] || time_entry.timer_running).to_s.to_bool,
       billable: (expected_output[:billable] || time_entry.billable).to_s.to_bool,
       time_spent: expected_output[:time_spent] || time_entry.blueprint.render_as_hash(time_entry, view: :summary)[:time_spent],
       executed_at: expected_output[:executed_at] || time_entry.executed_at.utc.iso8601,
       task_id: expected_output[:it_task_id] || time_entry.it_task_id,
       note: expected_output[:note] || time_entry.note,
       agent_id: expected_output[:agent_id] || time_entry.user_id,
       workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
       custom_fields: {},
     }
     }
  end

end
