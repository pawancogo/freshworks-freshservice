# frozen_string_literal: true
class Central::Sync::Models::TimeSheetForm < Central::Sync::Models::Base
  # Note: We are returning total_records as 1 here because we are allowing only single Timesheet form of Account.current in resync flow
  def total_records(max_batch_limit)
    1
  end

  def process_records(max_batch_limit)
    status = Central::SyncStatus.fetch(job_id)
    @central_push && push_to_central(Account.current.time_sheet_form)
    status&.update_progress(last_model_id: Account.current.time_sheet_form.id, records_processed: 1)
    status&.complete
  end

  def push_to_central(time_sheet_form)
    field_central_options = construct_central_options('time_sheet_field')
    choice_central_options = construct_central_options('timesheet_picklist_value')
    time_sheet_form.flat_fields.each do |form_field|
      form_field.send(:push_to_central_v2, form_field.collect_properties_v2(field_central_options))
      form_field.choices.each do |choice|
        choice.send(:push_to_central_v2, choice.collect_properties_v2(choice_central_options))
      end
    end
  end
end
