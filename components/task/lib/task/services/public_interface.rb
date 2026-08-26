# frozen_string_literal: true
module Task
  module Services
    class PublicInterface
      TASKABLE_TYPE_MAP = {
        problem_task: "Itil::Problem",
        change_task:  "Itil::Change",
        ticket_task:  "Helpdesk::Ticket"
      }.freeze

      def load_entity(entity_id:, entity_type: , account: ::Account.current)
        account.itil_tasks.find_by(display_id: entity_id, taskable_type: taskable_type(entity_type))
      end

      private

      def taskable_type(type)
        TASKABLE_TYPE_MAP[type]
      end
    end
  end
end
