# frozen_string_literal: true
class Itil::VendorsExportController < ExportController
  include ExportCsvUtil
  include Cmdb::CmdbHelper

  before_action { |c| c.requires_feature :cmdb }
  before_action :load_type, :parse_params, only: [:export_csv]

  def get_partial
    "itil/vendors/configure_export"
  end

  def export_fields(is_portal = false)
    @fields = []
    Cmdb::VendorFieldBlueprint.render_as_hash(@current_account.vendor_form.active_fields, view: :private_api).each do |field|
      @fields << { label: field[:label], value: field[:name], selected: field[:default] }
    end
    @fields
  end

  def export_csv
    last_vendors_export = current_user.data_exports.of_type(:vendor).last
    trans_key = (last_vendors_export.blank? || last_vendors_export.status == DataExport::EXPORT_STATUS[:completed] || !last_vendors_export.last_error.blank?) ? "info" : "already_running"
    params[:notice_message] = t("export_data.vendor_export.#{trans_key}")
    params[:redirect_path] = itil_vendors_path
    params[:exporter_type] = :vendor
    enqueue_job params
  end

  private

  def load_type
    @export_type = params[:export_type]
  end

  def parse_params
    params[:data_hash] = params[:data_hash].blank? ? [] : JSON.parse(params[:data_hash])
  end
end
