# frozen_string_literal: true
module ReferenceForm
  class ReferenceFormFieldsWorker < BaseWorker
    sidekiq_options queue: :reference_form_fields, retry: 0

    include Helpdesk::Utils::LocaleMethods

    def perform(args)
      begin
        set_current_user(args)
        set_locale
        set_current_ws(args)
        args[:reference_fields_service].constantize.new(args).call
      rescue => e
        Rails.logger.error "Error for Account with reference form #{args[:action]} #{Account.current.id}: #{e.message} \n #{e.backtrace}"
      end
    end
  end
end
