# frozen_string_literal: true
module Itil
  class StatusSlaTimerUpdate < BaseWorker
    sidekiq_options queue: :scripts, retry: 3

    def perform(args)
      args.deep_symbolize_keys!
      status_object = ::Itil::Status.find(args[:id])
      return unless status_object
      service_class(status_object.custom_field_type).new.handle_status_sla_timer_update(status_object)
    end

    def service_class(form_field_type)
      case form_field_type
      when 'Itil::ChangeField'
        ::Change::Public::SlaService
      when 'Itil::ProblemField'
        ::Problem::Public::SlaService
      end
    end
  end
end
