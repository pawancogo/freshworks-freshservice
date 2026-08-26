# frozen_string_literal: true
module Offboarding
  class DeleteFieldsWorker < BaseWorker
    sidekiq_options queue: :relatedtickets

    def perform(args)
      begin
        update_template_fields(args[:deleted_fields])
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error while updating fields in form template while deleting offboarding fields:  Exception: #{e.class} Exception Message: #{e.message}")
      end
    end

    private

    def update_template_fields(deleted_field_ids)
      @account = Account.current
      templates = @account.offboarding_templates
      templates.each do |template|
        template_data = template[:template_data]
        [:field_data, :software_data, :asset_data].each do |data_key|
          template_data[data_key] = template_data[data_key] - deleted_field_ids if template_data[data_key].present?
        end
        template.save!
      end
    end
  end
end
