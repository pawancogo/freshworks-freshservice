# frozen_string_literal: true
module FormServiceControllerMethods
  FIELD_CLASS_MAP = {
    vendor_field:      { klass: 'Itil::VendorFormField',        view: :private_api,               root: :vendor_fields },
    application_field: { klass: 'Cmdb::ApplicationFormField',   view: :application_private_api,   root: :application_fields },
    time_sheet_field:  { klass: 'Helpdesk::TimeSheetFormField', view: :private_api,               root: :time_sheet_fields },
    ticket_task_field: { klass: 'Itil::ItTaskField',            view: :private_api,               root: :ticket_task_fields,  synchronizer: 'TaskFieldsSynchronizer' },
    problem_task_field:{ klass: 'Itil::ItTaskField',            view: :private_api,               root: :problem_task_fields, synchronizer: 'TaskFieldsSynchronizer' },
    change_task_field: { klass: 'Itil::ItTaskField',            view: :private_api,               root: :change_task_fields,  synchronizer: 'TaskFieldsSynchronizer' },
    release_task_field:{ klass: 'Itil::ItTaskField',            view: :private_api,               root: :release_task_fields, synchronizer: 'TaskFieldsSynchronizer' },
    workspace_form_field:   { klass: 'WorkspaceFormField',           view: :private_api,               root: :workspace_form_fields },
    entity_field:     { klass: 'Entity::EntityFormField', view: :private_api,               root: :entity_form_fields }
  }

  def update
    error_messages = []
    begin
      fields_before_update = active_fields_json if sync_formserv_sb?
      parsed_fields = JSON.parse(params[cname])
      store_deleted_field_ids(parsed_fields) if Account.current.sandbox_v3?
      form_params = retrieve_parsed_params(parsed_fields, FIELD_CLASS_MAP[cname.to_sym][:klass])

      return render_tt_response(invoke_tt_service(form_params)) if respond_with_tt_service?

      scoper.update(form_params)
      unless scoper.errors.messages.any?
        update_form_meta
      else
        form_error = scoper.errors.messages
        if form_error[:fields].present?
          error_messages = form_error[:fields].first.is_a?(String) ? JSON.parse(form_error[:fields].first) : [form_error[:fields].first]
        elsif form_error[:save].present?
          error_messages = form_error[:save].collect{|h| h[:developerMessage]}
        end
        error_messages.map! do |msg|
          if msg[:developerMessage]  =~ /already exists/
            field_name = msg[:developerMessage].split(/'/)[-2] # Select Block
            # Error needs to be rendered based on label or name. Incase of default fields, retrieve labels
            # non-english custom field names should be matched with labels
            custom_err, error_field_label = resolve_duplicate_field_error(field_name)
            I18n.t("js_translations.employee_onboarding.errors.#{custom_err}", field_name: error_field_label)
          elsif msg.to_s.include?("Max custom fields reached".freeze) #[{:cf_d6=>["Max custom fields reached"]}]
            "#{msg.keys.first.to_s.sub('cf_', '')} - #{msg.values.first.first} <br>"
          elsif msg.to_s.include?("Duplicate choices are not allowed".freeze) # [{"field label"=>["Duplicate choices are not allowed"]}]
            "#{msg.keys.first} - #{msg.values.first.first}"
          elsif msg.to_s.include?('exceeded_status_count')
            fld_name = msg.keys.first
            "#{fld_name} : #{I18n.t('itil.it_tasks.form_fields.status.exceeded_status_count')}"
          elsif msg.to_s.include?('duplicate_soft_deleted_status')
            "#{I18n.t('itil.it_tasks.form_fields.status.duplicate_soft_deleted_status')}"
          elsif msg.to_s.include?('exceeded_choice_length')
            fld_name = msg.keys.first
            "#{fld_name} : #{I18n.t('catalog.category.item.custom_fields.dropdown_choice_length_exceeded', length: Task::Status::CHOICE_LENGTH_LIMIT)}"
          else
            I18n.t("js_translations.employee_onboarding.save_failure")
          end
        end
      end
      enqueue_reverse_sync if sync_formserv_sb?
    rescue => e
      NewRelic::Agent.notice_error(e, {:account => current_account.id} )
      error_messages = [I18n.t("js_translations.employee_onboarding.save_failure")]
    end
    unless error_messages.present?
      if sync_formserv_sb?
        fields_after_update = active_fields_json
        Sandbox::MarkFormservFieldChanges.new(scoper.class.name.underscore, scoper, fields_before_update, fields_after_update).perform
      end
      render_view(blueprint, active_fields , 200 , { view: FIELD_CLASS_MAP[cname.to_sym][:view], root: FIELD_CLASS_MAP[cname.to_sym][:root] })
    else
      error_msg = {}
      error_msg[:error_msg] = error_messages
      render_service_errors(error_msg, 400)
    end
  end

  def sync_formserv_sb?
    FIELD_CLASS_MAP[cname.to_sym][:klass].eql?('Itil::ItTaskField')
  end

  def active_fields_json
    JSON.parse(active_fields.to_json)
  end

  # Resolves duplicate field errors by determining the error type and field label.
  # Handles both default fields (like "Name", "Description") and custom fields.
  # Searches through sections and top-level fields to find the matching field.
  #
  # In workspace forms, all client-related fields (both default and custom) are typically
  # nested within sections (e.g., "client_form_fields", "email_domains", "primary_contact").
  # This method handles this structure by searching within sections as well as checking
  # top-level fields for other custom fields that may not be in sections.
  #
  # @param field_name [String] The name or label of the duplicate field
  # @return [Array<String, String>] A tuple containing:
  #   - error_type: Either "default_field_update_error" or "name_already_exists"
  #   - field_label: The label of the matching field, or nil if not found
  #
  # @example
  #   # Default field nested in client_form_fields section
  #   resolve_duplicate_field_error("Client name")
  #   # => ["default_field_update_error", "Client name"]
  #
  #   # Custom field that may be nested in a section or at top level
  #   resolve_duplicate_field_error("cf_custom_field")
  #   # => ["name_already_exists", "My Custom Field"]
  def resolve_duplicate_field_error(field_name)
    matching_field = find_field_by_name_or_label(field_name)
    error_type = default_field_labels.include?(field_name) ? "default_field_update_error" : "name_already_exists"
    [error_type, matching_field.try(:label)]
  end

  # Finds a field by searching for a match on either name or label.
  # Searches within custom sections (nested fields) and at the top level.
  #
  # Workspace forms organize fields hierarchically with sections containing fields:
  # - Default client fields are nested in sections like "client_form_fields", "email_domains"
  # - Custom fields can be nested within custom sections or exist at the top level
  # - This method handles both scenarios by iterating through all sections and top-level fields
  #
  # @param field_name [String] The name or label to search for
  # @return [Object, nil] The matching field object, or nil if not found
  #
  # @example
  #   # For a default field nested in client_form_fields section
  #   find_field_by_name_or_label("name")
  #   # => #<WorkspaceFormField name="name" label="Client name">
  #
  #   # For a custom field nested in a custom section
  #   find_field_by_name_or_label("cf_nested_field")
  #   # => #<WorkspaceFormField name="cf_nested_field" label="Nested Custom Field">
  #
  #   # For a top-level custom field (not in any section)
  #   find_field_by_name_or_label("cf_custom")
  #   # => #<WorkspaceFormField name="cf_custom" label="My Custom Field">
  def find_field_by_name_or_label(field_name)
    scoper.fields.each do |field_or_section|
      if field_or_section.field_type == :custom_section
        found = field_or_section.fields.detect { |field| matches_field?(field, field_name) }
        return found if found
      end

      return field_or_section if matches_field?(field_or_section, field_name)
    end
    nil
  end

  # Checks if a field matches the given field_name by comparing against both name and label.
  #
  # @param field [Object] The field object to check
  # @param field_name [String] The name or label to match against
  # @return [Boolean] true if the field's name or label matches field_name
  #
  # @example
  #   matches_field?(field, "cf_custom")
  #   # => true (if field.name == "cf_custom" or field.label == "cf_custom")
  def matches_field?(field, field_name)
    field.name == field_name || field.label == field_name
  end

  def store_deleted_field_ids(fields)
    @deleted_field_ids = fields.select { |field| field['action'].eql?('delete') }
    @deleted_field_ids = @deleted_field_ids.map { |field| field['id'] }
  end

  def enqueue_reverse_sync
    return unless valid_reverse_sync?
    args = {
      synchronizer_name: FIELD_CLASS_MAP[cname.to_sym][:synchronizer],
      field_data: active_fields_json,
      deleted_record_ids: @deleted_field_ids,
      user_id: User.current.id,
      options: {
        module_type: cname.to_sym
      }
    }
    SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, args)
  end

  def valid_reverse_sync?
    Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.has_sandbox?
  end

  def respond_with_tt_service?
    false
  end
end
