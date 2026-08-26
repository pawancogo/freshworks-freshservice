class FreshdeskErrorsMailer < ActionMailer::Base
  
  layout "email_font"
  include EmailHelper
  
  def error_email(object, params, e, options={}) 
    headers = {
      to: (options[:recipients] || Helpdesk::EMAIL[:devops_email]),
      from: Helpdesk::EMAIL[:requester_from_address],
      subject: (options[:subject] || "Error in #{object.class.name}"),
      sent_on: Time.zone.now
    }
    headers.merge!(make_header("Error Email", -1, INTERNAL))
    @object = object
    @params = params
    @error  = e
    @additional_info = options[:additional_info]
    @query = options[:query]
    mail(headers) do |part|
      part.html { render "error_email" }
    end
  end 
  
  def error_in_crm(model) 
    headers = {
      :to    => AppConfig['billing_email'],
      :from  => "kiran@freshdesk.com",
      :cc    => "vijayaraj@freshdesk.com",
      :subject => "Error while adding to Marketo",
      :sent_on => Time.now
    }
    headers.merge!(make_header("Error In CRM", -1, INTERNAL))
    @model = model
    mail(headers) do |part|
      part.html { render "error_in_crm" }
    end
  end

  def spam_blocked_alert(options={}) 
    headers = {
      to: Helpdesk::EMAIL[:spam_watcher],
      from: Helpdesk::EMAIL[:requester_from_address],
      cc: Helpdesk::EMAIL[:devops_email],
      subject: (options[:subject] || "Abnormal load by spam watcher"),
      sent_on: Time.zone.now
    }
    headers.merge!(make_header("Spam Blocked Alert", -1, INTERNAL))
    @additional_info = options[:additional_info]
    mail(headers) do |part|
      part.html { render "spam_blocked_alert", :formats => [:html] }
    end
  end

  def memcached_cleanup_alert(options={})
    headers = {
      to: Helpdesk::EMAIL[:devops_email],
      from: Helpdesk::EMAIL[:requester_from_address],
      cc: Helpdesk::EMAIL[:spam_watcher],
      subject: (options[:subject] || "Memcached cleanup alert"),
      sent_on: Time.zone.now
    }
    headers.merge!(make_header("Memcached Cleanup Alert", -1, INTERNAL))
    @additional_info = options[:additional_info]
    mail(headers) do |part|
      part.html { render "memcached_cleanup_alert", :formats => [:html] }
    end
  end
end