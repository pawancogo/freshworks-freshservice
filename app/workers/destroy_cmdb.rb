class DestroyCmdb < BaseWorker
	include Itil::OthersRedis
	include Asset::Cache::CiType
	include Itil::CustomReports::ReportsHelper
	
	sidekiq_options queue: :destroy_cmdb

	def perform(args)
		redis_key = Itil::RedisKeys::FEATURE_DATA_DROP
		date_today = Date.today.to_time.to_i
		accounts = []
		redis_arr = get_others_sorted_key(redis_key,date_today,date_today)
		redis_arr.each do |account_id|
			acc_id = account_id.to_i
			begin
				Sharding.select_shard_of(acc_id) do
					account = Account.fetch_by_id(acc_id)
					next unless account
					account.make_current
					remove_others_sorted_key(redis_key,acc_id) and next unless account.subscription.non_asset_plan? && !account.features_included?(:cmdb)
					if sorted_key_exists(redis_key,acc_id)
						destroy_cmdb_details(acc_id)
						remove_others_sorted_key(redis_key,acc_id)
						accounts << acc_id
					end
				end
			rescue => e
				NewRelic::Agent.notice_error(e, {:account_id => acc_id} )
			end
		end
		api_params = {:accounts => accounts, :module_type => "cmdb_ci", :activity => "Facts Deletion for Assets"}
		if api_params[:accounts].any?
			api_params[:query] = "DELETE FROM %s WHERE account_id IN (#{api_params[:accounts].join(',')})"
		    execute_query_on_reports_server(api_params)
		end 
	end

private

	def destroy_cmdb_details(account_id)
		Catalog::Item.where(account_id: account_id).update_all("product_id = NULL")
		Itil::FeatureConstants::FEATURE_TABLES.each { |table| execute_sql(delete_query(table, account_id, Itil::FeatureConstants::ADDITIONAL_CMDB_TABLE_CONDITIONS[table])) }
		Itil::FeatureConstants::REPORT_TABLES.each { |table| execute_sql(delete_reports_query(table, account_id)) }
		Account.current.vendor_form.destroy
    Account.current.cmdb_application_form.destroy
    Account.current.workflows.configitem_workflows.destroy_all
		Account.current.service_authentications.where(service_type: Cmdb::Discovery::Constants::DISCOVERY_TOOLS).destroy_all
		clear_ci_types_cache(account_id)
		clear_es_index(account_id)
	end


	def clear_es_index(account_id)
		SearchService::Client.new(account_id).remove_docs_of('configitem')
		#SearchService::Client.new(account_id).remove_docs_of('softwareapplication')
	end

	def delete_query(table_name, account_id, conditions = nil)
		"DELETE FROM #{table_name} WHERE account_id = #{account_id}#{ ' AND ' + conditions if conditions.present?}"
	end 

    def delete_reports_query(table_name,account_id)
        case table_name.to_sym 
    	    when :scheduled_tasks
    			"DELETE scheduled_tasks 
            	 FROM itil_custom_reports INNER JOIN scheduled_tasks
            	 ON itil_custom_reports.id = scheduled_tasks.schedulable_id 
            	 WHERE schedulable_type = 'Itil::CustomReport' AND module_type != 1 AND scheduled_tasks.account_id = #{account_id}"
    		when :schedule_configurations
    			"DELETE FROM schedule_configurations WHERE account_id = #{account_id} AND scheduled_task_id 
    		 	 NOT IN (SELECT id FROM scheduled_tasks WHERE account_id = #{account_id} AND schedulable_type = 'Itil::CustomReport')"
    		when :itil_custom_reports
    	    	"DELETE FROM itil_custom_reports WHERE account_id = #{account_id} AND module_type != 1"
        end
    end

	def execute_sql(delete_query)
		ActiveRecord::Base.execute(delete_query)
	end

end
