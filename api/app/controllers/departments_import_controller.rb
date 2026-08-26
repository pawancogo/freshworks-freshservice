# frozen_string_literal: true

class DepartmentsImportController < ImportController
  skip_before_action :load_object, only: [:import_status, :sample_csv, :map_fields, :enqueue_job]

  private

  def header_fields
    transform_form_fields.map { |field| field[:label] }
  end

  def transform_form_fields
    WorkspaceStrategies::Helpers::Department.fetch('import_fields')
  end

  def import_module
    'department'
  end

  def import_scoper
    current_account.departments_import
  end

  def load_redis_key
    Redis::RedisKeys::DEPARTMENT_IMPORT % { account_id: current_account.id }
  end

  def save_new_import
    current_account.create_departments_import(
      {
        import_type: import_module,
        status: Admin::DataImport::ZEN_IMPORT_STATUS[:started],
        source: Admin::DataImport::IMPORT_TYPE[:departments]
      })
  end

  def worker_job_class
    Import::ImportDepartment
  end

  def build_import_params
    super.tap do |params|
      params[:email] = current_user.email
      params[:departments] = params[:file_info]
      params[:redis_key] = load_redis_key
    end
  end
end
