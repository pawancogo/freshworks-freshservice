class Itil::ProblemFieldsController  < Itil::CustomFormFieldsController
  after_action :update_formserv_form, if: :formserv_writes_enabled?, only: [:update]

  def scoper(account = current_account)
    Workspace.current.problem_fields.visible
  end

  def enqueue_reverse_sync
    SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
      table_name: 'Itil::CustomFormField',
      module_name: 'Itil::ProblemField',
      deleted_record_ids: @deleted_field_ids,
      user_id: User.current.id
    }) if valid_reverse_sync?
    super
  end

  def module_name
    "Problem"
  end

  def create_field(field_details, account = current_account)
    field_details = update_id_info_in_payload(field_details)
    if formserv_writes_enabled?
      db_field = super unless formserv_only_write_mode?
      return if db_field && db_field.errors.present?

      formserv_fields_collection.add_field(payload_builder(field_details: field_details, field_override: db_field, action: :create))
      track_field_action(:field_create, field_details[:id])
    else
      super
    end
  end

  def edit_field(field_details)
    field_details = update_id_info_in_payload(field_details)
    if formserv_writes_enabled?
      fld_details = field_details.dup
      unless formserv_only_write_mode?
        success = super
        return if !success && @invalid_fields.present?
      end
      formserv_field = formserv_fields_collection.form_context.get_form.fields.find { |f| f.id == fld_details[:id].to_s }
      formserv_fields_collection.add_field(payload_builder(field_details: fld_details, field_override: formserv_field, action: :update))
      track_field_action(:field_update, fld_details[:id])
    else
      super
    end
  end

  def delete_field(field_details)
    if formserv_writes_enabled?
      unless formserv_only_write_mode?
        success = super
        return if !success
      end

      formserv_field = formserv_fields_collection.form_context.get_form.fields.find { |f| f.id == field_details[:id].to_s }

      if formserv_only_write_mode?
        @schedule_field_reset_field_id_name[formserv_field.id] = formserv_field.name
        formserv_field.nested_fields.each { |nested_field| @schedule_field_reset_field_id_name[nested_field.id] = nested_field.name } if formserv_field.nested_field?
      end

      formserv_fields_collection.add_field(payload_builder(field_details: field_details.merge({ deleted: true }), field_override: formserv_field, action: :delete))
      track_field_action(:field_delete, field_details[:id])
    else
      super
    end
  end

  private

  def formserv_fields_collection
    return @formserv_fields_collection if @formserv_fields_collection.present?

    form_context = Workspace.current.global_workspace? ? Itil::GlobalProblemFormContext.new : Itil::WorkspaceProblemFormContext.new
    @formserv_fields_collection = FormService::Field::FieldsCollection.new(form_context: form_context)
  end

  def formserv_writes_enabled?
    config = Account.current.formserv_module_configuration_from_cache('Itil::ProblemField')
    config.try(:write_mode_formserv?) || false
  end

  def formserv_only_write_mode?
    config = Account.current.formserv_module_configuration_from_cache('Itil::ProblemField')
    config.try(:write_mode_formserv_only?) || false
  end

  def update_id_info_in_payload(field_details)
    return field_details if !formserv_writes_enabled? || field_details[:field_type] == ::FormService::Field::Constants::FIELD_TYPE_BY_NAME[:category]

    if field_details[:field_type].to_sym == :default_status
      status_field = Account.current.global_problem_form.fields.detect { |field| field.field_type == :default_status }
      choices_value_to_id_map = status_field.choices.each_with_object({}) { |choice, hsh| hsh[choice.value] = choice.id }
      choice_redis_key = Redis::RedisKeys.key(:problemfield_display_id, Account.current.id)
      Itil::FormFields::StatusFieldPayloadIdUpdaterService.new(field_details: field_details, choice_redis_key: choice_redis_key, choices_value_to_id_map: choices_value_to_id_map).update
    else
      Itil::FormFields::PayloadIdUpdaterService.new(field_details: field_details, choice_redis_key: Itil::PicklistValue.id_generator_redis_key_proc.call).update
    end
  end

  def payload_builder(field_details:, field_override:, action:)
    if field_details[:field_type] == 'nested_field'
      field_override_by_level = { level1: field_override, level2: field_override.try(:second_level_field), level3: field_override.try(:third_level_field) }
      Itil::FormFields::DependentFieldPayloadBuilder.new(field_details: field_details, field_override_by_level: field_override_by_level, action: action).build
    else
      Itil::FormFields::FieldPayloadBuilder.new(field_details: field_details, field_override: field_override, action: action).build
    end
  end

  def custom_field_accessible_keys
    formserv_writes_enabled? ? Itil::CustomField::DUAL_WRITES_ITIL_CUSTOM_FIELD_ACCESSIBLE_KEYS : Itil::CustomField::ITIL_CUSTOM_FIELD_ACCESSIBLE_KEYS
  end

  def nested_field_accessible_keys
    formserv_writes_enabled? ? Itil::CustomField::DUAL_WRITES_ITIL_NESTED_FIELD_ACCESSIBLE_KEYS : Itil::CustomField::ITIL_NESTED_FIELD_ACCESSIBLE_KEYS
  end

  def nested_field_levels(field_details)
    formserv_writes_enabled? ? field_details[:levels] : super
  end

  def update_formserv_form
    return if @formserv_fields_collection.blank?

    begin
      form_context = formserv_fields_collection.form_context
      tenant = tenant_for_formserv_reconciliation(form_context)
      form_snapshot = form_context.get_form(tenant)
      service_form_id = form_snapshot&.service_form_id

      FormService::FormAccess::FormAccessService.new(form_context).update_form(formserv_fields_collection.payload_fields)

      enqueue_field_crud_reconciliation(service_form_id: service_form_id)
    rescue => e
      Rails.logger.error("Error updating Formserv form for ProblemField: account_id: #{Account.current.id}, workspace_id: #{Workspace.current.try(:display_id)}, error: #{e.class} - #{e.message}, backtrace: #{e.backtrace && e.backtrace.join("\n")}")
      NewRelic::Agent.notice_error(e, { error_desc: "problem_fields_formserv_update_failure for account: #{Account.current.id}" })
    end
  end

  def track_field_action(use_case, field_id)
    @field_crud_actions ||= []
    @field_crud_actions << { use_case: use_case, field_id: field_id }
  end

  def resolve_reconciliation_use_case
    return nil if @field_crud_actions.blank?

    use_cases = @field_crud_actions.map { |a| a[:use_case] }.uniq
    (use_cases.size == 1) ? use_cases.first.to_s : 'field_crud'
  end

  def reconciliation_field_ids
    return nil if @field_crud_actions.blank?

    @field_crud_actions.filter_map { |a| a[:field_id] }.uniq
  end

  def enqueue_field_crud_reconciliation(service_form_id: nil)
    use_case = resolve_reconciliation_use_case
    return if use_case.nil?

    form_context = formserv_fields_collection.form_context
    tenant = tenant_for_formserv_reconciliation(form_context)
    service_form_id ||= form_context.get_form(tenant)&.service_form_id
    return if service_form_id.blank?

    form_scope = Workspace.current.global_workspace? ? "global" : "workspace"
    field_ids = reconciliation_field_ids

    args = {
      current_account_id: Account.current.id,
      use_case: use_case,
      form_scope: form_scope,
      service_form_id: service_form_id
    }
    args[:workspace_id] = Workspace.current.display_id unless Workspace.current.global_workspace?
    args[:field_ids] = field_ids if field_ids.present?

    GlobalSidekiqWorker.enqueue(Problem::FormservWriteReconciliationWorker, args)
  rescue StandardError => e
    Rails.logger.error("[Formserv WriteReconciliation] Failed to enqueue #{use_case} reconciliation " \
                       "for account: #{Account.current.id} - #{e.message}")
  end

  def tenant_for_formserv_reconciliation(form_context)
    form_context.is_a?(Itil::GlobalProblemFormContext) ? Account.current : Workspace.current
  end

  def enqueue_itil_field_values_nullification_worker
    mod_type = module_name.downcase.to_sym
    if formserv_only_write_mode?
      itil_formserv_field_values_nullification_worker(mod_type)
    else
      itil_field_values_nullification_worker(mod_type)
    end
  end

  def itil_formserv_field_values_nullification_worker(mod_type)
    SidekiqWorker.enqueue(UpdateFormservItilFieldValueSidekiq, {
      custom_field_ids: @schedule_field_reset_field_id_name.keys,
      mod: mod_type,
      workspace_id: Workspace.current.try(:display_id)
    })
  end
end
