module Workers
    class DepartmentReportsMigration
        extend Resque::AroundPerform
        
    @queue = "archive_reports_migration_data"

                class << self
                    include ::Reports::Constants
                    include ::Reports::Redshift
                    include ::Reports::ArchiveData
                    
                    include ::Redis::RedisKeys
                    include ::Itil::RedisKeys
                    include ::Redis::ReportsRedis
                         
      def perform(args)
        args.symbolize_keys!
        account_id, regenerate = args[:account_id], args.key?(:regenerate)
				start_date, end_date = args[:start_date].to_date, args[:end_date].to_date

        begin
            migration_started_for_account = Time.zone.now.utc.strftime("%Y-%m-%d")
            args[:migration_started_for_account] = migration_started_for_account 
            export_hash = REPORT_MIGRATION_STATS_EXPORT_HASH % {:account_id => account_id}
 
            begin
              archive(args)
            rescue Exception =>ex
                 FreshdeskErrorsMailer.error_email(nil, nil, nil,{
                  :subject => "Migration Archive failed for account : #{account_id}, error message is: #{ex.message} ",:recipients => "velmurugan@freshdesk.com"
                }).deliver_custom
                msg  = ex.message
                if msg.include? "consider increasing server sort buffer size" then
                 post_migration_job(args)
                 return
                else 
                 raise ex  
                end

            end
            
            load_regenerated_data(args) 
            yesterday_date = Time.zone.now.to_date.yesterday.to_date
            if end_date>=yesterday_date then
              post_migration_job(args)
            end

        rescue Exception => e
            puts e.message
            puts e.backtrace.inspect
             stats_date = start_date.strftime("%Y-%m-%d 00:00:00");
              stats_date_time = Time.zone.parse(stats_date)
              add_to_reports_hash(REPORT_MIGRATION_STATS_EXPORT_HASH % {:account_id => account_id},"date",
                                    stats_date_time.strftime("%Y-%m-%d"),604800)
    
            FreshdeskErrorsMailer.error_email(nil, nil, nil,{
                  :subject => "Migration for department population is terminated,message:#{e.message}",:recipients => "velmurugan@freshdesk.com"
                }).deliver_custom
            raise e
        end  
      end

def split_days(start_date,end_date)

  toreturn = start_date+50.day
  toreturn = end_date if toreturn > end_date
end

      def post_migration_job(args)
            account_id = args[:account_id]
            remove_reports_member "REPORTS_DATA_MIGRATION_LIST", account_id
            account_ids = $redis_others.smembers("REPORTS_DATA_MIGRATION_LIST")
            move_redshift_table if account_ids.empty? 
             
      end

       def merge_reports_keys
              
            Sharding.execute_on_all_shards do
              Sharding.run_on_replica do
                account_ids  = Account.current_pod.active_accounts.select('accounts.id').map {|x| x.id}
                account_ids.each do |account_id|
                            
                export_hash = REPORT_STATS_EXPORT_HASH % {:account_id => account_id}
                backup_hash = REPORT_STATS_EXPORT_HASH_BACKUP % {:account_id => account_id}
                rename_reports_members(export_hash,backup_hash)

=begin
                migration_export_hash = REPORT_MIGRATION_STATS_EXPORT_HASH % {:account_id => account_id}
                migration_completed_date = get_reports_hash_value(migration_export_hash, "date")
                add_to_reports_hash(REPORT_STATS_EXPORT_HASH % {:account_id => account_id},"date",
                                                                        migration_completed_date,604800) if !migration_completed_date.nil?
=end
                
                migration_export_hash = REPORT_MIGRATION_STATS_EXPORT_HASH % {:account_id => account_id}
                p migration_export_hash
                rename_reports_members(migration_export_hash,export_hash)

                migration_redis_key = REPORT_MIGRATION_REGENERATE_KEY % {:account_id => account_id}
                reports_redis_key = REPORT_STATS_REGENERATE_KEY % {:account_id => account_id}
                set_of_dates = set_reports_members migration_redis_key

                unless set_of_dates.empty?
                    add_to_reports_set(reports_redis_key,set_of_dates)
                end    
            
                #remove_reports_redis_key migration_export_hash
                #remove_reports_redis_key migration_redis_key
              end            
            end    
          end
      end

      def move_redshift_table
          
          move_original_table = 'alter table helpdesk_report_stats rename to helpdesk_report_stats_backup'
          execute_redshift_query(move_original_table)
          replace_new_table = 'alter table helpdesk_report_stats_migration rename to helpdesk_report_stats'
          execute_redshift_query(replace_new_table)   
          vacuum_query = %(VACUUM #{REPORTS_TABLE}) # cleaning up deleted space and re sorting the table
          execute_redshift_query(vacuum_query).clear
          merge_reports_keys
          remove_reports_redis_key "REPORTS_MIGRATION_STARTED_AT"
          remove_reports_redis_key "REPORTS_DATA_MIGRATION_LIST"
          FreshdeskErrorsMailer.error_email(nil, nil, nil,{
                  :subject => "Migration table shift completed............",:recipients => "velmurugan@freshdesk.com"
                }).deliver_custom
      
      end


      def load_regenerated_data(args)

            start_date = args[:start_date]
            account_id = args[:account_id]
            begin
            @regenerate_folder = %(#{$st_env_name}/temp/#{account_id})
            files_arr = CloudAdapter::Storage.find_with_prefix(@regenerate_folder, S3_CONFIG[:reports_bucket])
            return if files_arr.count == 0
            query = %(COPY helpdesk_report_stats_migration(#{REDSHIFT_COLUMNS.join(", ")})
                    from 's3://#{S3_CONFIG[:reports_bucket]}/#{$st_env_name}/temp/#{account_id}/#{start_date}/' 
                    credentials 'aws_iam_role=#{S3_CONFIG[:iam_role]}'
                    delimiter '|' IGNOREHEADER 1 ROUNDEC REMOVEQUOTES MAXERROR 100000;)    
            
            execute_redshift_query(query).clear
            #files_arr.batch_delete!
            rescue Exception => ex
             
              FreshdeskErrorsMailer.error_email(nil, nil, nil,{
                  :subject => "Migration load failed  for account : #{account_id}, error message is: #{ex.message}",:recipients => "velmurugan@freshdesk.com"
                }).deliver_custom
              raise ex
            end
        end
    end
  end

end

