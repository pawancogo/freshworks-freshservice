# frozen_string_literal: true
module Task
  class UpdateTaskableAgentColumns < BaseWorker
    sidekiq_options queue: :update_taskable_entity_columns

    def perform(args)
      account = Account.current
      account.itil_tasks.update_all_in_batches( { parent_owner_id: nil }, { parent_owner_id: args[:user_id] } )
    end
  end
end
