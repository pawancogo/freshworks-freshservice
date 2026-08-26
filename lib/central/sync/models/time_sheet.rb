# frozen_string_literal: true

module Central::Sync::Models
  class TimeSheet < Base
    attr_reader :workable_id, :workable_type

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'helpdesk_time_sheets',
            updated_at: 'helpdesk_time_sheets'
        },
        equals: {
            workable_id: 'helpdesk_time_sheets',
            workable_type: 'helpdesk_time_sheets'
        },
        in: {
          id: 'helpdesk_time_sheets'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @workable_id, @workable_type = parse_workable_id_and_type(args)
    end

    private

    def association
      :time_sheets
    end

    def parse_workable_id_and_type(args)
      return [args[:ticket_id], Helpdesk::Ticket.name] if args[:ticket_id].present?
      return [args[:problem_id], Itil::Problem.name] if args[:problem_id].present?
      return [args[:change_id], Itil::Change.name] if args[:change_id].present?
      [args[:release_id], Itil::Release.name] if args[:release_id].present?
    end
  end
end
