# frozen_string_literal: true
module Task
  module TaskFormHelper
    def self.ticket_task_form(account)
      account.ticket_task_form
    end

    def self.problem_task_form(account)
      account.problem_task_form
    end

    def self.change_task_form(account)
      account.change_task_form
    end

    def self.release_task_form(account)
      account.release_task_form
    end

    def self.task_form_fields(account, module_type)
      safe_send(module_type.to_s + '_task_form',  account).fields
    end

    def self.active_task_form_fields(account, module_type)
      safe_send(module_type.to_s + '_task_form',  account).active_fields
    end
  end
end
