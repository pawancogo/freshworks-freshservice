namespace :migrate_department_ids do
  desc 'Regenerate data for all the accounts with department details'
  task :restart => [:reset_keys,:reset,:migrate]
  task :migratedate => [:reset,:migrate]
  task :migrate => :environment do
  	#include Reports::Redshift
  	#create_redshift_table
   	# add_migration_resque	
  end


 task :reset => :environment do
 	include Reports::Redshift
 	
 	begin
 		drop_redshift_temp_table
 	rescue Exception => exx

 	end

 	begin
 		create_redshift_table
 	rescue Exception =>ex
 		msg  = ex.message
 		if !msg.include? "already exists" then raise ex
 		end
 	end

 end


task :revert => :environment do
 	include Reports::Redshift
 	 include Redis::RedisKeys
     include Itil::RedisKeys
     include Redis::ReportsRedis
     include Reports::Constants
      
     move_original_table1 = 'alter table helpdesk_report_stats rename to helpdesk_report_stats_reverted'
     execute_redshift_query(move_original_table1)
      
      move_original_table = 'alter table helpdesk_report_stats_backup rename to helpdesk_report_stats'
      execute_redshift_query(move_original_table)
         
          FreshdeskErrorsMailer.error_email(nil, nil, nil,{
                  :subject => "Migration table shift completed............",:recipients => "velmurugan@freshdesk.com"
               }).deliver_custom
 	Sharding.execute_on_all_shards do
              Sharding.run_on_replica do
                account_ids  = Account.current_pod.active_accounts.select('accounts.id').map {|x| x.id}
                account_ids.each do |account_id|  
                export_hash = REPORT_STATS_EXPORT_HASH % {:account_id => account_id}
                backup_hash = REPORT_STATS_EXPORT_HASH_BACKUP % {:account_id => account_id}
                rename_reports_members(backup_hash,export_hash)
              end            
            end    
          end
end

task :reset_keys => :environment do
 	include Reports::Redshift
 	 include Redis::RedisKeys
     include Itil::RedisKeys
     include Redis::ReportsRedis
     include Reports::Constants

 	 remove_reports_redis_key "REPORTS_MIGRATION_STARTED_AT"
     remove_reports_redis_key "REPORTS_DATA_MIGRATION_LIST"
 	Sharding.execute_on_all_shards do
              Sharding.run_on_replica do
                account_ids  = Account.current_pod.active_accounts.select('accounts.id').map {|x| x.id}
                account_ids.each do |account_id|  
                migration_export_hash = REPORT_MIGRATION_STATS_EXPORT_HASH % {:account_id => account_id}
                migration_redis_key = REPORT_MIGRATION_REGENERATE_KEY % {:account_id => account_id}
                remove_reports_redis_key migration_export_hash
                remove_reports_redis_key migration_redis_key
              end            
            end    
          end
 end
end

def drop_redshift_temp_table
	drop_table = 'DROP TABLE helpdesk_report_stats_migration'
begin
	execute_redshift_query(drop_table).clear
rescue Exception => e
end	

end

def create_redshift_table

redshift_table_query = %q(CREATE TABLE helpdesk_report_stats_migration (received_tickets int NOT NULL DEFAULT '0' encode runlength,
resolved_tickets int NOT NULL DEFAULT '0' encode runlength,backlog_tickets  int NOT NULL DEFAULT '0' encode runlength,
avg_resp_time float DEFAULT NULL encode bytedict,avg_resp_time_by_bhrs float DEFAULT NULL encode bytedict,
first_responded_tickets int NOT NULL DEFAULT '0' encode runlength,
first_resp_time int DEFAULT NULL encode delta32k,first_resp_time_by_bhrs int DEFAULT NULL encode bytedict,
resolution_time int DEFAULT NULL encode delta32k,
resolution_time_by_bhrs int DEFAULT NULL encode bytedict,customer_interactions int NOT NULL DEFAULT '0' encode runlength,
agent_interactions int NOT NULL DEFAULT '0' encode runlength,num_of_reopens int NOT NULL DEFAULT '0' encode runlength,
assigned_tickets int NOT NULL DEFAULT '0' encode runlength,num_of_reassigns int NOT NULL DEFAULT '0' encode runlength,
fcr_tickets int NOT NULL DEFAULT '0' encode runlength,sla_tickets int NOT NULL DEFAULT '0' encode runlength,
happy_rated_tickets int NOT NULL DEFAULT '0' encode runlength,neutral_rated_tickets int NOT NULL DEFAULT '0' encode runlength,
unhappy_rated_tickets int NOT NULL DEFAULT '0' encode runlength,
ticket_type varchar(255) DEFAULT NULL encode runlength,priority int DEFAULT '1' encode bytedict,
source int DEFAULT '0' encode runlength,status int DEFAULT '0' encode bytedict,
account_id bigint DEFAULT NULL encode bytedict,requester_id bigint DEFAULT NULL encode delta32k,
responder_id bigint DEFAULT NULL encode bytedict,group_id bigint DEFAULT NULL encode bytedict,
product_id bigint DEFAULT NULL encode bytedict,survey_rating int DEFAULT NULL encode bytedict,
customer_id bigint DEFAULT NULL encode bytedict,
created_hour int DEFAULT NULL encode bytedict,resolved_hour int DEFAULT NULL encode bytedict,
created_at timestamp DEFAULT NULL encode bytedict,
ffs_01 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL encode runlength,
ffs_02 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL encode runlength,
ffs_03 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL encode runlength,
ffs_04 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_05 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_06 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_07 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_08 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_09 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_10 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_11 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_12 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_13 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_14 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_15 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_16 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_17 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_18 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_19 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_20 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_21 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_22 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_23 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_24 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_25 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_26 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_27 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_28 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_29 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
ffs_30 varchar(255) COLLATE utf8_unicode_ci DEFAULT NULL,
department_id bigint DEFAULT NULL encode bytedict) SORTKEY(account_id, created_at))
execute_redshift_query(redshift_table_query).clear

end

def split_days(start_date,end_date)
=begin	
	interval=50
	toreturn = end_date
	count = 0
	start_date.upto(end_date) do |day|
		toreturn = day.to_date if count==interval
		count+=1
	end
	return toreturn
=end	
	toreturn = start_date+50.day
    toreturn = end_date if toreturn > end_date
    p "new toreturn date is____"
    p toreturn

end

# TODO: LegacyReport: Cleanup
def add_migration_resque
	include Reports::Constants
	include Redis::ReportsRedis
	include Redis::RedisKeys

Sharding.execute_on_all_shards do
					
			Sharding.run_on_replica do
					migration_started_at = Time.zone.now.utc
					set_reports_redis_key("REPORTS_MIGRATION_STARTED_AT",migration_started_at)  

					Account.current_pod.active_accounts.find_in_batches(:batch_size => 500) do |accounts|
							accounts.each do |account|
							id, Time.zone = account.id, account.time_zone
							yesterday_date_in_tz = Time.zone.now.to_date.yesterday
							export_hash = REPORT_MIGRATION_STATS_EXPORT_HASH % {:account_id => id}
							account_previouse_archive_date = get_reports_hash_value(export_hash, "date")
							last_export_date = account_previouse_archive_date ? account_previouse_archive_date.to_date+ 1.day : account.created_at.to_date
							end_date = split_days(last_export_date,yesterday_date_in_tz.to_date)
							unless last_export_date > end_date
               # Resque.enqueue(Workers::DepartmentReportsMigration, {:account_id => id, :start_date => last_export_date, 
               #  :end_date => end_date.to_date, :department_report_migration => true})
					     add_to_reports_set("REPORTS_DATA_MIGRATION_LIST",id)
              end 
          end
				end		
			end	
		end

end
