# frozen_string_literal: true

class Itil::ProductsExportController < ExportController
  include ExportCsvUtil
  include Cmdb::CmdbHelper

  before_action { |c| c.requires_feature :cmdb }
  before_action :load_type, :parse_params, only: [:export_csv]

  def get_partial
    'itil/products/configure_export'
  end

  def export_fields(is_portal = false)
    fields = get_csv_headers
    fields
  end

  def export_csv
    last_products_export = current_user.data_exports.of_type(:product).last
    transl_key = (last_products_export.blank? || last_products_export.status == DataExport::EXPORT_STATUS[:completed] || !last_products_export.last_error.blank?) ? "info" : "already_running"
    params[:notice_message] = t("export_data.product_export.#{transl_key}")
    params[:redirect_path] = itil_products_path
    params[:exporter_type] = :product
    enqueue_job params
  end

  def populate_fields
    @export_type = 'product'
    render partial: 'itil/products/load_fields_for_export', locals: {csv_headers: export_fields}
  end

  private

  def load_type
    @export_type = params[:export_type]
  end

  def parse_params
    params[:data_hash] = params[:data_hash].blank? ? [] : JSON.parse(params[:data_hash])
  end
end
