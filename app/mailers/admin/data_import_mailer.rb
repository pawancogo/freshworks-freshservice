class Admin::DataImportMailer < ApplicationMailer

  include EmailHelper

  layout "email_font"
  
 def import_email(options={})
    headers = {
      :to      => options[:email],
      :from    => Freshservice::Support.email,
      :subject => "Data Import for #{options[:domain]}",
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    mail(headers) do |part|
      part.html { render "import_email", :formats => [:html] }
    end
  end 
  
   def import_error_email(options={})
    headers = {
      :to      => options[:user][:email],
      :from    => Freshservice::Support.email,
      :subject => "Data Import for #{options[:domain]}",
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    @user = options[:user][:name]
    mail(headers) do |part|
      part.html { render "import_error_email", locals: { error_message: "#{options[:message]}", import_type: "#{options[:import_type]}" }, formats: [:html] }
    end
  end 

  def import_format_error_email(options={}) 
    headers = {
      :to        => options[:user][:email],
      :from      => Freshservice::Support.email,
      :subject   => "Data Import for #{options[:domain]}",
      :sent_on   => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    @user = options[:user][:name]
    mail(headers) do |part|
      part.html { render "import_format_error_email", :formats => [:html] }
    end
  end

  def import_summary(options={})
    headers = {
      :to        => options[:user][:email],
      :from      => Freshservice::Support.email,
      :subject   => "Import from Zendesk successful",
      :sent_on   => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    @user = options[:user][:name]
    mail(headers) do |part|
      part.html { render "import_summary", :formats => [:html] }
    end
  end 
  
  def google_contacts_import_email(options)
    headers = {
      :from    => Freshservice::Support.email,
      :to      => options[:email],
      :subject => "Successfully imported Google contacts for #{options[:domain]}",
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    @last_stats = options[:status]
    mail(headers) do |part|
      part.html { render "google_contacts_import_email", :formats => [:html] }
    end
  end

  def google_contacts_import_error_email(options)
    headers = {
      :from    => Freshservice::Support.email,
      :to      => options[:email],
      :subject => "Error in importing Google contacts for #{options[:domain]}",
      :sent_on => Time.now,
      "Reply-to" => "",
      "Auto-Submitted" => "auto-generated", 
      "X-Auto-Response-Suppress" => "DR, RN, OOF, AutoReply"
    }
    mail(headers) do |part|
      part.html { render "google_contacts_import_error_email", :formats => [:html] }
    end
  end

  def products_import_status_email(options = {})
    @failed_count = options[:import_status]["failed"].to_i
    @unprocessed = options[:import_status]["total"].to_i - (options[:import_status]["added"].to_i + options[:import_status]["updated"].to_i + options[:import_status]["failed"].to_i)
    import_status = (@failed_count == 0 && @unprocessed == 0) ? "Successful" : "Failure Details"
    set_email_config
    headers = {
      :subject                        => "Products Import from CSV #{import_status}",
      :to                             => options[:user][:email],
      :from                           => options[:from],
      :date                           => Time.now,
      "Reply-to"                      => "",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    headers.merge!(make_header('Products Import Notification', Account.current&.id))
    @options = options

    mail(headers) do |part|
      part.html { render "products_import_status_email", formats: [:html] }
    end
  end

  def vendors_import_status_email(options = {})
    @failed_count = options[:import_status]["failed"].to_i
    @unprocessed = options[:import_status]["total"].to_i - (options[:import_status]["added"].to_i + options[:import_status]["updated"].to_i + options[:import_status]["failed"].to_i)
    import_status = (@failed_count == 0 && @unprocessed == 0) ? "Successful" : "Failure Details"
    headers = {
      :subject                        =>  "Vendors from CSV #{import_status}",
      :to                             => options[:user][:email],
      :from                           => options[:from],
      :date                           => Time.now,
      "Reply-to"                      => "",
      "Auto-Submitted"                => "auto-generated",
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    @options = options
    mail(headers) do |part|
      part.html { render "vendors_import_status_email", formats: [:html] }
    end
  end

  def items_import_status_email(options={})
    @failed_count = options[:import_status]["failed"].to_i
    @unprocessed = options[:import_status]["total"].to_i - (options[:import_status]["added"].to_i + options[:import_status]["updated"].to_i + options[:import_status]["failed"].to_i)
    import_status = @failed_count == 0 && @unprocessed == 0 ? "Successful" : "Failure Details"

    headers = {
      :subject                        =>  "Asset Import from CSV #{import_status}",
      :to                             => options[:user][:email],
      :from                           => Freshservice::Support.email,
      :date                           => Time.now,
      "Reply-to"                      => "", 
      "Auto-Submitted"                => "auto-generated", 
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }
    @options = options
    
    mail(headers) do |part|
      # part.text { render "items_import_status_email.plain" }
      part.html { render "items_import_status_email", formats: [:html] }
    end
  end 
  
  def freshservice_import_summary(options={})
    headers = {
      :subject                        => "Import from #{options[:source]} to Freshservice #{options[:status]} for account #{options[:domain]}",
      :to                             => options[:user][:email],
      :from                           => Freshservice::Support.email,
      :date                           => Time.now,
      "Reply-to"                      => "", 
      "Auto-Submitted"                => "auto-generated", 
      "X-Auto-Response-Suppress"      => "DR, RN, OOF, AutoReply"
    }

    @options = options
    @user = options[:user][:name]
    
    if options[:file_path].present?
      file_name = options[:file_path].split("/").last
      attachments[file_name] = { content: File.read(options[:file_path], mode: "rb") }
    end

    mail(headers) do |part|
      # part.text { render "freshservice_import_summary.plain" }
      part.html { render "freshservice_import_summary", formats: [:html] }
    end
  end

  def scale_failed_alert(options = {})
    headers = {
      subject: "Account import instance needs your attention!",
      to: Helpdesk::EMAIL[:noc_email],
      from: Freshservice::Support.email,
      sent_on: Time.now,
      "Reply-to": "",
      "Auto-Submitted": "auto-generated", 
      "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
    }
    @options = options
    mail(headers) do |part|
      part.html { render "start_failed_alert", formats: [:html] }
    end
  end
end
