# frozen_string_literal: true
class Export::Base < BaseWorker
  sidekiq_options queue: :itilExportQueue, termination_period: Export::Util::EXPORT_DEFAULT_TERMINATION # 259200 sec

  EXPORTER_TYPE_HASH = {ci: Asset::CiExporter, contract: Contract::ContractExporter, itil: Itil::AdvancedExporter,
                        software: Software::SoftwareExporter, purchase_order: Export::PurchaseOrderExporter,
                        product: Cmdb::ProductsExporter, business_object_record: Export::BusinessObjectRecordsExporter,
                        vendor: Cmdb::VendorsExporter, calendar: Export::CalendarExporter, cab: Export::CabExporter,
                        pir: Ticket::PirExporter, pir_template: PostIncidentReport::TemplateExporter}

  def perform(export_params)
    EXPORTER_TYPE_HASH[export_params[:exporter_type].to_sym].new(export_params).export
  end

  def terminate_job(args = [{}])
    super(args)
  end
end
