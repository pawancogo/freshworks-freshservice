# frozen_string_literal: true

module Central::Sync::Models
  class Approval < Base
    attr_reader :approvable_id, :approvable_type

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'itil_approvals',
        updated_at: 'itil_approvals'
      },
      equals: {
        approvable_id: 'itil_approvals',
        approvable_type: 'itil_approvals'
      },
      in: {
        id: 'itil_approvals'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @approvable_id, @approvable_type = parse_approvable_id_and_type(args)
    end

    private

    def association
      :approvals
    end

    def parse_approvable_id_and_type(args)
      return [args[:ticket_id], 'Helpdesk::Ticket'] if args[:ticket_id].present?
      [args[:change_id], 'Itil::Change'] if args[:change_id].present?
    end
  end
end
