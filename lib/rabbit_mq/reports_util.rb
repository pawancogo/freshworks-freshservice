module RabbitMq::ReportsUtil

  include FsRabbitMq::FactoryReportsUtil
  # TODO: LegacyReport: Cleanup
  def send_to_reports(uuid, exchange, message, key)
    nil
  end
  # TODO: LegacyReport: Cleanup

  def direct_sqs_push(uuid, exchange, message, key)
    nil
  end

  def write_to_db(uuid, exchange, message, key, e)
    Sharding.run_on_primary do
      handle_sidekiq_fail(uuid, exchange, message, key, e)
    end
  rescue => e
    NewRelic::Agent.notice_error(e,{:custom_params => {:description => "RabbitMq Publish Error",
                                                        :message => message.to_json }})
    HelpdeskReports::Logger.log("ETL - Publisher - ALL PUBLISHING MEDIUMS FAILED!",e)
  end

end