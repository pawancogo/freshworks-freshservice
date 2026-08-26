# frozen_string_literal: true
class LocationImportController < ImportController
  skip_before_action :load_object, only: [:import_status, :sample_csv, :map_fields, :enqueue_job]

  private

  def header_fields
    WorkspaceStrategies::Helpers::Location.fetch('form_fields').map { |field| field[:label] }
  end

  def import_module
    'location'
  end

  def import_scoper
    current_account.location_import
  end

  def load_redis_key
    Redis::RedisKeys::LOCATION_IMPORT % { account_id: current_account.id }
  end

  def transform_form_fields
    WorkspaceStrategies::Helpers::Location.fetch('form_fields').map { |field| { name: field.name, label: field.label, required: field.required } }
  end

  def save_new_import
    current_account.create_location_import({source: Admin::DataImport::IMPORT_TYPE[:locations]})
  end

  def worker_job_class
    Import::LocationImportWorker
  end
end
