class Pom::PurchaseOrderExportController < ExportV2Controller
  skip_before_action :load_object, only: [:export_csv]
  before_action :validate_filter_params, only: [:export_csv]

  def export_csv
    params[:notice_message] = t("purchase_orders.export_start")
    params[:exporter_type] = :purchase_order
    params[:export_type] = :purchase_order
    enqueue_job params

    @response_data = {message: params[:notice_message]}
    render "/response"
  end

  private

  def validate_filter_params
    super([:filter, :start_date, :end_date, purchase_order_export: {}])
  end
end
