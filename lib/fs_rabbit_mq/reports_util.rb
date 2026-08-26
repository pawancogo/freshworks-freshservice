module FsRabbitMq::ReportsUtil
  
  include FsRabbitMq::FactoryReportsUtil
  # TODO: LegacyReport: Cleanup
  def send_to_reports(exchange,message)
    nil
  end
  # TODO: LegacyReport: Cleanup

  def direct_sqs_push(message)
    nil
  end

  def write_to_db(message,e)
    Sharding.run_on_primary do
      EnterpriseReports::FailedEtlMsg.create(:body => message.to_json, 
                              :failure_type => EnterpriseReports::FailedEtlMsg::FAILURE_TYPE[:sqs],
                              :exception => "Error While sending to failed sqs - #{e.inspect}\n\n #{(e.backtrace||[])[0..20].join('\n')}"
                            )
    end
  rescue => e
    serialize_to_file(message)
    HelpdeskReports::Logger.log("ETL - Publisher - ALL PUBLISHING MEDIUMS FAILED - Wrote to FILE!!!",e)
  end

  def serialize_to_file(message)
    failed_msgs_log.info(message.to_json)
  rescue => e
    NewRelic::Agent.notice_error(e, {
      :custom_params => {
        :description => "FATAL EXCEPTION while logging failed msgs - ETL Message lost",
        :etl_msg => message.to_json
      }
    })
  end

  def failed_msgs_log
    @@failed_msgs_log ||= Logger.new("#{Rails.root}/log/etl_publisher_failed_msgs.log")
  end

end