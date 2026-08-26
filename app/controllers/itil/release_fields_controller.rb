class Itil::ReleaseFieldsController < Itil::CustomFormFieldsController

  def scoper(account = current_account)
    Workspace.current.release_fields.visible
  end

  def enqueue_reverse_sync
    SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
      table_name: 'Itil::CustomFormField',
      module_name: 'Itil::ReleaseField',
      deleted_record_ids: @deleted_field_ids,
      user_id: User.current.id
    }) if valid_reverse_sync?
    super
  end

  def module_name
    "Release"
  end

end
