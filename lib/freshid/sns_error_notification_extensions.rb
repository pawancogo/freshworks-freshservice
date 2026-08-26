module Freshid::SnsErrorNotificationExtensions
  def notify_error(subject, error_hash, e = nil)
    return nil if staging_env? && skip_error(error_hash)
    subject = "#{Rails.env} :: #{Account.current.try(:id)} :: #{subject}"
    message = "args = #{error_hash.inspect}"
    message += "\n\nEXCEPTION\n#{e.message}\n#{e.backtrace.try(:join, '\n')}" if e
    DevNotification.publish(SNS["freshid_notification_topic"], subject, message)
    nil
  end

  private

  def staging_env?
    !AppConfig['base_domain'][Rails.env].include?('freshservice') 
  end

  def skip_error error_hash
    !Freshid.domain_mapping_class.find_by(domain: error_hash[:domain]).try(:account_id)
  end
end