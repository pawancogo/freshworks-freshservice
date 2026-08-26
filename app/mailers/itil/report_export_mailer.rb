class Itil::ReportExportMailer < ApplicationMailer

	layout "email_font"

	include HelpdeskReports::Constants::Export
	include EmailHelper

	TEMPLATE = {
		regular: {
		  html: "itil_custom_report_export",
		  plain: "itil_custom_report_export"
		},
		scheduled: {
		  html: "itil_custom_report_scheduled_export",
		  plain: "itil_custom_report_scheduled_export"
		}
	}

	NO_DATA_TEMPLATE = {
		regular: {
		  html: "no_itil_custom_report_export",
		  plain: "no_itil_custom_report_export"
		},
		scheduled: {
		  html: "no_itil_custom_report_scheduled_export",
		  plain: "no_itil_custom_report_scheduled_export"
		}
	}

	FORMAT_VS_CONTENT_TYPE = {
		"pdf" => "application/pdf",
		"xls" => "application/vnd.ms-excel"
	}

	def report_export options
	    set_email_config
	    set_report_label(options)
	    headers = mail_headers(options, "Report Export")

	    @user = options[:user]
	    @url = options[:url]
	    @destination_type = options[:destination_type]
	    @c_report = options[:c_report]
	    @description = options[:description]

	    template_type = options[:scheduled_report] ? :scheduled : :regular

	    if options[:file_path].present?
			random_hash = SecureRandom.urlsafe_base64(8)
			file_name = options[:file_path].split("/").last
			attachments[file_name] = {
		      mime_type: "#{FORMAT_VS_CONTENT_TYPE[options[:file_format]]}", 
		      content: File.read(options[:file_path], :mode => "rb")
		   	}
	      	headers['Content-Disposition'] = "attachment; filename=\"#{file_name}\""
			headers['X-Attachment-Id'] = random_hash
	    else
	    	@export_url = options[:export_url]
    	end

	    mail(headers) do |part|
			part.text { render TEMPLATE[template_type][:plain], formats: [:text] }
			part.html { render TEMPLATE[template_type][:html], formats: [:html] }
	    end

	end

	def no_report_data options = {}
		set_email_config
		set_report_label(options)
		headers = mail_headers(options, "No Report Data")

		headers.merge!({subject: "No data for your report - #{CGI.unescapeHTML(options[:c_report].name)}"})
		
		@user = options[:user]
		template_type = options[:scheduled_report] ? :scheduled : :regular

		mail(headers) do |part|
			part.text { render NO_DATA_TEMPLATE[template_type][:plain], formats: [:text] }
			part.html { render NO_DATA_TEMPLATE[template_type][:html], formats: [:html] }
	    end
	end

	private

	def mail_headers(options, mail_type)
		headers = {
		  subject: mail_subject(options),
		  to: options[:recipients],
		  from: Account.current.default_friendly_email,
		  date: Time.now,
		  "Reply-to": "",
		  "Auto-Submitted": "auto-generated",
		  "X-Auto-Response-Suppress": "DR, RN, OOF, AutoReply"
		}
		headers.merge!(make_header(mail_type, options[:user].present? ? options[:user].account_id : nil))
	end

	def set_report_label(options)
		options.merge!({report_name: CGI.unescapeHTML(options[:c_report].name)})
	end

	def mail_subject options
		if options[:scheduled_report]
		  "#{CGI.unescapeHTML(options[:subject])}"
		else
		  destination_type = options[:destination_type] || "self"
		  I18n.t("export_data.itil_custom_report_export.email_to_#{destination_type}_subject") % {:report_name => CGI.unescapeHTML(options[:c_report].name), :sender_name => options[:user].name}
		end
	end
	
end