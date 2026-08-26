# frozen_string_literal: true
module Task
  class UpdateTaskableGroupColumns < BaseWorker
    sidekiq_options queue: :update_taskable_entity_columns

    def perform(args)
      account = Account.current
      id = args[:deleted_group_id]
      account.itil_tasks.completed_tasks.update_all_in_batches( { parent_group_id: nil }, { parent_group_id: id } )
      account.itil_tasks.non_completed_tasks.update_all_in_batches( { parent_group_id: nil, parent_owner_id: nil }, { parent_group_id: id })
    end
  end
end
