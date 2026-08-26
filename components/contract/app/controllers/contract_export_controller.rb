class ContractExportController < ExportController
	def export_csv
	    params[:notice_message] = t("export_data.contract_export.info")
        params[:redirect_path] = cmdb_contract_filter_default_path(filter_name:'active')
	    params[:exporter_type] = :contract
	    enqueue_job params
  	end
end