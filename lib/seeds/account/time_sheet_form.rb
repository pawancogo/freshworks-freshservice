# frozen_string_literal: true
module Seeds
  module Account
    class TimeSheetForm < Seeds::BaseFixture
      def seed
        return if current_account.nil?
        time_sheet_form = current_account.time_sheet_form || current_account.build_time_sheet_form(name: 'Time Sheet Form'.freeze, fields: FormService::TimeSheetFields.get_default_fields)
        begin
          time_sheet_form.save! if time_sheet_form.new_record?
        rescue => e
          form_errors = time_sheet_form ? time_sheet_form.errors.messages : nil
          NewRelic::Agent.notice_error(e, custom_params: { description: "Error occurred while creating Time Sheet form for ACC ID = #{current_account.id}", form_errors: form_errors.to_s })
        end
      end
    end
  end
end
