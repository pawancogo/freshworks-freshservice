module FsRabbitMq::Subscribers::Itil::LocationUser::Reports
  
  include FsRabbitMq::Subscribers::Itil::ReportsSubscriberProperties
  
  def mq_reports_location_user_properties action
    {
     :location_id         => id,
     :account_id          => account_id
    }
  end
end