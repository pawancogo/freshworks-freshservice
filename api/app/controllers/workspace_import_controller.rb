# frozen_string_literal: true
class WorkspaceImportController < ImportController
  skip_before_action :load_object, only: [:import_status, :sample_csv, :map_fields, :enqueue_job]

  private

  def workspace_form_fields
    current_account.workspace_form_from_cache.active_fields.reject { |field| field.type == FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_section] || Client::UNSUPPORTED_FIELDS_FOR_IMPORT.include?(field.name) }
  end

  def header_fields
    transform_form_fields.map { |field| field[:label] }
  end

  def import_module
    'workspace'
  end

  def import_scoper
    current_account.workspace_import
  end

  def load_redis_key
    Redis::RedisKeys::WORKSPACE_IMPORT % { account_id: current_account.id }
  end

  def transform_form_fields
    visible_fields = filter_visible_fields(workspace_form_fields)
    visible_fields.map { |field| build_field_hash(field) }
  end

  # Filters fields that are visible for import
  def filter_visible_fields(fields)
    fields.select(&:visible)
  end

  # Builds the field hash with name, label, and required status
  def build_field_hash(field)
    {
      name: field.name,
      label: build_field_label(field),
      required: field.required
    }
  end

  # Builds the field label with remapping and translation logic
  def build_field_label(field)
    remapped_field_name = Import::Constants::WORKSPACE_FIELD_TO_TRANSLATION_KEY_MAP[field.name]
    remapped_field_name.present? ? "#{I18n.t(remapped_field_name)}" : field.label
  end

  def build_import_params
    import_params = super
    import_params[:import_type] = 'client'
    import_params
  end

  def save_new_import
    current_account.create_workspace_import({source: Admin::DataImport::IMPORT_TYPE[:workspaces]})
  end

  def worker_job_class
    # Triggers Import::WorkspaceImportWorker or Import::ClientImportWorker
    "Import::#{WorkspaceService::Manager.get_service.entity}ImportWorker".constantize
  end
end
