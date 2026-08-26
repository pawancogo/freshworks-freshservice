# frozen_string_literal: true
class NullifyAgentDependents < BaseWorker
  sidekiq_options queue: :nullify_dependent_entities

  def perform(args)
    account = Account.current
    set_current_user(args)
    user_id = args[:user_id]
    account.tickets.update_all_in_batches({responder_id: nil}, {responder_id: user_id}, {exec_method_name: {send_to_esv2_and_central: [true]}})
    account.itil_tasks.update_all_in_batches({owner_id: nil}, {owner_id: user_id}, {
        exec_method_name: {send_to_esv2_and_central: [true], publish_to_rabbitmq: ['task', 'update', {owner_id: [user_id, nil]}]}
    })
    account.problems.update_all_in_batches({owner_id: nil}, {owner_id: user_id}, {
        exec_method_name: {send_to_esv2_and_central: [true], publish_to_rabbitmq: ['problem', 'update', {owner_id: [user_id, nil]}]}
    })
    account.itil_changes.update_all_in_batches({owner_id: nil}, {owner_id: user_id}, {
        exec_method_name: {send_to_esv2_and_central: [true], publish_to_rabbitmq: ['change', 'update', {owner_id: [user_id, nil]}]}
    })
    account.releases.update_all_in_batches({owner_id: nil}, {owner_id: user_id}, {
        exec_method_name: {send_to_esv2_and_central: [true], publish_to_rabbitmq: ['release', 'update', {owner_id: [user_id, nil]}]}
    })
    # TODO: should we need to exec send_to_esv2 method also?
    account.config_items.update_all_in_batches({agent_id: nil}, {agent_id: user_id}, {
        exec_method_name: {push_to_central_v2: nil, publish_to_rabbitmq: ['cmdb', 'update', {agent_id: [user_id, nil]}]}
    })
    account.itil_tasks.update_all_in_batches( { parent_owner_id: nil }, { parent_owner_id: user_id } )
    account.catalog_requested_documents.update_all_in_batches({ user_id: nil, updated_at: Time.now.utc }, { user_id: user_id }, { exec_method_name: { push_to_central_v2: nil }})
    account.catalog_requested_documents.update_all_in_batches({ owner_id: nil, updated_at: Time.now.utc }, { owner_id: user_id }, { exec_method_name: { push_to_central_v2: nil }})
    # Cleanup user lookup field values in document templates
    enqueue_user_lookup_cleanup(user_id)
  end

  private

  def enqueue_user_lookup_cleanup(user_id)
    SidekiqWorker.enqueue(
      DocumentGenerator::FieldValueCleanupWorker,
      cleanup_type: :user_lookup_deletion,
      user_id: user_id
    )
  end
end
