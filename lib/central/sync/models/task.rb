# frozen_string_literal: true

module Central::Sync::Models
  class Task < Base
    attr_reader :taskable_id, :taskable_type

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'itil_tasks',
            updated_at: 'itil_tasks'
        },
        equals: {
            taskable_id: 'itil_tasks',
            taskable_type: 'itil_tasks'
        },
        in: {
          id: 'itil_tasks'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @taskable_id, @taskable_type = parse_taskable_id_and_type(args)
    end

    private

    def scoper
      super.unscope(where: :deleted)
    end

    def association
      :itil_tasks
    end

    def parse_taskable_id_and_type(args)
      return [args[:ticket_id], 'Helpdesk::Ticket'] if args[:ticket_id].present?
      return [args[:problem_id], 'Itil::Problem'] if args[:problem_id].present?
      return [args[:change_id], 'Itil::Change'] if args[:change_id].present?
      [args[:release_id], 'Itil::Release'] if args[:release_id].present?
    end
  end
end
