# frozen_string_literal: true
class NullifyGroupDependents < BaseWorker
  sidekiq_options queue: :nullify_dependent_entities

  def perform(args)
    account = Account.current
    set_current_user(args)
    args.deep_symbolize_keys!
    id = args[:deleted_group_id]
    account.tickets.resolved.update_all_in_batches( { group_id: nil }, { group_id: id }, args[:ticket_nullify_params])
    account.tickets.unresolved.update_all_in_batches( { group_id: nil, responder_id: nil }, { group_id: id }, args[:ticket_nullify_params])
    nullify_from_pcr(account, id)
    account.config_items.update_all_in_batches( { group_id: nil}, { group_id: id }, { exec_method_name: { send_to_esv2_and_central: nil } } )
    account.cmdb_contracts.update_all_in_batches( { group_id: nil, updated_at: Time.now.utc }, { group_id: id }, { exec_method_name: { push_to_central_v2: nil } } )
    account.all_email_configs.update_all_in_batches({ group_id: nil}, { group_id: id }, { exec_method_name: { push_to_central_v2: nil }})
    account.catalog_requested_documents.update_all_in_batches({ group_id: nil, updated_at: Time.now.utc }, { group_id: id }, { exec_method_name: { push_to_central_v2: nil }})
    nullify_from_itil_task(account, id)
    nullify_eob_eof_tkt_templates(account.onboarding_templates, id)
    nullify_eob_eof_tkt_templates(account.offboarding_templates, id)
  end

  private

  def nullify_eob_eof_tkt_templates(templates, id)
    templates.each do |template|
      next unless template.group_id.eql?(id.to_s)
      template.template_data['custom_data']['group_id'] = ''
      template.save
    end
  end

  def nullify_from_pcr(account, id)
    %w(problems itil_changes releases).each do |module_name|
      account.safe_send(module_name).resolved.update_all_in_batches( { group_id: nil }, { group_id: id }, { exec_method_name: { send_to_esv2_and_central: [true] } } )
      account.safe_send(module_name).unresolved.update_all_in_batches( { group_id: nil, owner_id: nil }, { group_id: id }, { exec_method_name: { send_to_esv2_and_central: [true] } } )
    end
  end

  def nullify_from_itil_task(account, id)
    account.itil_tasks.completed_tasks.update_all_in_batches( { group_id: nil }, { group_id: id }, { exec_method_name: { send_to_esv2_and_central: [true] } } )
    account.itil_tasks.non_completed_tasks.update_all_in_batches( { group_id: nil, owner_id: nil }, { group_id: id }, { exec_method_name: { send_to_esv2_and_central: [true] } } )
    account.itil_tasks.completed_tasks.update_all_in_batches( { parent_group_id: nil }, { parent_group_id: id } )
    account.itil_tasks.non_completed_tasks.update_all_in_batches( { parent_group_id: nil, parent_owner_id: nil }, { parent_group_id: id } )
  end
end
