class Ticket::RestoreAllSpamTickets < BaseWorker
  
  sidekiq_options queue: :restore_spam_tickets 

  def perform(args)
    account = Account.current
    users = account.users.with_conditions( ["id in (?) and deleted_at IS NOT NULL",args[:user_ids] ] )
    users.each do |user|
      spams = Helpdesk::Ticket.spam_created_in(user)
      spams.update_all( { :spam => false }, 
        ["helpdesk_tickets.account_id = ?",account.id] )
      user.class.where(:id => user.id, :account_id => user.account_id).update_all(:deleted_at => nil)
      # for reports
      begin
        spams.each do |ticket|
          begin
            ticket.manual_publish_to_rmq("update", RabbitMq::Constants::RMQ_REPORTS_TICKET_KEY, 
              { :model_changes => { spam: [true, false] }, 
                :ingest_timestamp => Time.now.to_f, :skip_comparison => true })
          rescue => e
            HelpdeskReports::Logger.log("ETL manual publish - Spam conversion", e)
          end
        end
      rescue => e
        HelpdeskReports::Logger.log("ETL manual publish - Spam conversion - Failed for user - #{user.id}", e)
      end
    end
  rescue Exception => e
    puts "something is wrong: #{e.message}::#{e.backtrace.join("\n")}"
  end
end
