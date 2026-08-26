# frozen_string_literal: true
module Itil
  class DepartmentsImportController < Admin::AdminController
    include ImportCsvUtil
    include DepartmentUtil

    before_action :validate_params, only: [:map_fields, :import_data]
    before_action :file_info, only: :import_data

    def csv_import_progress
      import_in_progress = current_account.departments_import.present?
      respond_to do |format|
        format.json  { render json: { is_import_running: import_in_progress } }
      end
    end

    def map_fields
      begin
        import_fields
        @headers = header_hash(@rows.first)
        render partial: 'map_fields'
      rescue => e
        Rails.logger.error("Error while validating the department import mapped fields :: #{e&.message}")
        redirect_to itil_departments_path, flash: { error: t(:'flash.customers_import.wrong_format') }
      end
    end

    def import_data
      if fields_mapped?
        current_account.create_departments_import({ status: Admin::DataImport::ZEN_IMPORT_STATUS[:started], source: Admin::DataImport::IMPORT_TYPE[:departments] })
        SidekiqWorker.enqueue(Import::ImportDepartment, worker_params)
        redirect_to itil_departments_path, flash: { info: msp_content_change('flash.import.departments_import_success') }
      else
        redirect_to itil_departments_path
      end
    end

    private

    def validate_params
      session_fields = session[:map_fields]
      redirect = false
      error_message = nil
      if session_fields.nil? || params[:file].present?
        redirect = true if params[:file].blank?
        error_message = 'flash.customers_import.no_file'
      elsif session_fields[:file_path].nil? || session_fields[:file_name].nil? || params[:fields].blank?
        redirect = true
        error_message = 'flash.customers_import.failure'
        session.delete(:map_fields)
      end
      redirect_to itil_departments_path,
                  flash: { error: t(:"#{error_message}") } if redirect
    end

    def worker_params
      {
        account_id: current_account.id,
        email: current_user.email,
        departments: {
          file_name: @file_name,
          file_location: @file_location,
          fields: @field_params
        }
      }
    end
  end
end
