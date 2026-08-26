#PURPOSE: If a custom field is deleted, this worker updates the Custom Report (removes custom field property) w.r.t filters, fields and chart_metrics
#INPUT:  (account_id,deleted_custom_field_name)
#SIGNIFICANCE: Deleted custom field property(if any in Custom Report) is removed from  Custom Report object

class Workers::Itil::UpdateCustomReports
  extend Resque::AroundPerform
  
  @queue = "custom_report_queue"
  
  class << self
      def perform args
        args.symbolize_keys!
        custom_reports = []
        Sharding.select_shard_of(args[:account_id]) do
          Sharding.run_on_replica do
            account = Account.current
            if args[:module_id] == 5 && args[:ci_type_id].present? #Invoked for CMDB - CI Type Delete 
              custom_reports = account.custom_reports.where("module_type = ? and ( filter_hash LIKE ? or filter_hash LIKE ? or chart_metrics LIKE ? or attributes_list LIKE ?)",args[:module_id],Mysql2::Client.escape("%ci_type_id: \"#{args[:ci_type_id]}\"%"),Mysql2::Client.escape("%value: \"#{args[:ci_type_id]}\"%"),Mysql2::Client.escape("%#_{args[:ci_type_id]}%"),Mysql2::Client.escape("%ci_type_id: \"#{args[:ci_type_id]}\"%"))
            else
              custom_reports = account.custom_reports.where("module_type = ? and ( filter_hash LIKE ? or chart_metrics LIKE ? or attributes_list LIKE ?)", args[:module_id] ,Mysql2::Client.escape("%#{args[:custom_field_name]}%"),Mysql2::Client.escape("%#{args[:custom_field_name]}%"),Mysql2::Client.escape("%#{args[:custom_field_name]}%"))
            end
          end # End of Slave Sharding  
          custom_reports.each do |report|
            begin
              Sharding.run_on_primary do
                if report.evaluate_for_custom_field(args) 
                   report.modified = true
                   report.save!
                end
              end
            rescue  => e
              NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Error occured while updating custom reports", :report_id=> report.id, :account_id =>Account.current.id, :module_id => report.module_type}})
            end # End of begin rescue block
          end # End of Custom Report loop
        end # End of All Shards Sharding
      end
  end
end