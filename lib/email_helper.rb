module EmailHelper
	include ActionView::Helpers::NumberHelper

  class NokogiriTimeoutError < Exception
  end

  class HtmlSanitizerTimeoutError < Exception
  end

  MAX_TIMEOUT = 7 # Sendgrid's timeout is 25 seconds
  REQUEST_TIMEOUT = 25
  SENDGRID_RETRY_TIME = 4.hours.to_i
  MAX_PROCESSING_TIME = 3.minutes.to_i
  BATCHING_COUNT = 50
  SYSTEM = 'SYSTEM'.freeze
  TRANSACTION = 'TRANSACTION'.freeze
  NOTIFICATION = 'NOTIFICATION'.freeze
  MONITORING = 'MONITORING'.freeze
  INTERNAL = 'INTERNAL'.freeze
  PRICING_TEAM = 'nexus-alert@freshservice.com'.freeze
  BILLING_INCIDENTS = 'product-billing-incidents@freshworks.com'.freeze
  AUTO_SUBMITTED = "Auto-Submitted"
  AUTO_RESPONSE_SUPPRESS = "X-Auto-Response-Suppress"
  REPLY_TO = "Reply-to"
  AUTO_GENERATED = "auto-generated"
  AUTO_REPLY = "DR, RN, OOF, AutoReply"
  COMMUNICATION = 'COMMUNICATION'.freeze
  TFS_ELIGIBILITY_SUBJECT = 'Your account is eligible for Field Suggester'.freeze
  PREDICTIVE_INTELLIGENCE_SUBJECT = 'Freddy’s response suggestions are here'.freeze

  MAIL_TYPES = {
    "user_activation" => EmailNotification::USER_ACTIVATION,
    "user_invitation" => EmailNotification::USER_INVITATION_FRESHID,
    "agent_invitation" => EmailNotification::USER_INVITATION_FRESHID,
    "email_activation" => "Email Activation",
    "password_reset_instructions" => EmailNotification::PASSWORD_RESET,
    "agent_added_to_workspace" => EmailNotification::AGENT_ADDED_TO_WORKSPACE,
    "agent_removed_from_workspace" => EmailNotification::AGENT_REMOVED_FROM_WORKSPACE,
    "workspace_deleted" => EmailNotification::WORKSPACE_DELETED
  }

  WORKSPACE_NOTIFICATION_TYPES = [
    EmailNotification::AGENT_ADDED_TO_WORKSPACE,
    EmailNotification::AGENT_REMOVED_FROM_WORKSPACE,
    EmailNotification::WORKSPACE_DELETED
  ]

  def workspace_notifications
    templates = common_notification_templates
    templates.merge!(esm_specific_notification_templates) if Account.current.esm_cloud_type?
    templates.values
  end

  def esm_specific_notification_templates
    {
      EmailNotification::USER_ACTIVATION => {
        notification_type: EmailNotification::USER_ACTIVATION,
        account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        requester_notification: true,
        agent_notification: true,
        agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />Your {{service_desk_name}} account has been created.<br /><br />Click the url below to activate your account!<br /><br />{{activation_url}}<br /><br />If the above URL does not work try copying and pasting it into your browser. If you continue to have problems, please feel free to contact us.<br /><br />Regards,<br />{{service_desk_name}}</p>',
        requester_template: '<p>Hi {{contact.name_for_email}},<br /><br />A new {{service_desk_name}} account has been created for you.<br /><br />Click the url below to activate your account and select a password!<br /><br />{{activation_url}}<br /><br />If the above URL does not work try copying and pasting it into your browser. If you continue to have problems, please feel free to contact us.<br/><br/>Regards,<br/>{{service_desk_name}}</p>',
        requester_subject_template: '{{portal_name}} user activation',
        agent_subject_template: '{{portal_name}} user activation'
      },
    }
  end

  def common_notification_templates
    {
      EmailNotification::AGENT_ADDED_TO_WORKSPACE => {
        notification_type: EmailNotification::AGENT_ADDED_TO_WORKSPACE,
        account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        requester_notification: false,
        agent_notification: true,
        agent_template: '<p>Hi,<br /><br />You have been added as an agent to {{workspace_name}} workspace in {{service_desk_name}} ({{service_desk_url}}).<br /><br />Click <a href="{{activation_url}}">here</a> to go to your account.<br/><br/>Thanks, <br/>{{service_desk_name}} <br/></p>',
        agent_subject_template: 'Added to {{workspace_name}} workspace in {{service_desk_name}}'
      },
      EmailNotification::AGENT_REMOVED_FROM_WORKSPACE => {
        notification_type: EmailNotification::AGENT_REMOVED_FROM_WORKSPACE,
        account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        requester_notification: false,
        agent_notification: true,
        agent_template: "<p>Hi,<br /><br />You have been removed as an agent from {{workspace_name}} workspace in {{service_desk_name}} ({{service_desk_url}}).</p>",
        agent_subject_template: 'Removed from {{workspace_name}} workspace in {{service_desk_name}}'
      },
      EmailNotification::WORKSPACE_DELETED => {
        notification_type: EmailNotification::WORKSPACE_DELETED,
        account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        requester_notification: false,
        agent_notification: true,
        agent_template: "<p>Hi,<br /><br /> '{{workspace_name}}' workspace in {{service_desk_name}} ( {{service_desk_url}} ) has been permanently deleted. Any data contained in the workspace has been deleted and is no longer retrievable.<br/><br/>This action was performed by {{performed_agent}} ( {{performed_agent_email}} ) at {{performed_time}}.<br/><br/>Thanks, <br/>
        Freshservice Customer Support</p>",
        agent_subject_template: 'Workspace deleted in {{service_desk_name}}'
      },
      EmailNotification::USER_ACTIVATION => {
        notification_type: EmailNotification::USER_ACTIVATION,
        account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        requester_notification: true,
        agent_notification: true,
        agent_template: '<p>Hi {{agent.name_for_email}},<br /><br />Your {{service_desk_name}} account has been created.<br /><br />Click the url below to activate your account!<br /><br />{{activation_url}}<br /><br />If the above URL does not work try copying and pasting it into your browser. If you continue to have problems, please feel free to contact us.<br /><br />P. S. New to Freshservice? Learn how to use the service desk by enrolling in <a href="https://www.freshworks.com/academy/?utm_source=agent-activation&utm_medium=email">Freshworks Academy</a>.<br /><br />Regards,<br />{{service_desk_name}}</p>',
        requester_template: '<p>Hi {{contact.name_for_email}},<br /><br />A new {{service_desk_name}} account has been created for you.<br /><br />Click the url below to activate your account and select a password!<br /><br />{{activation_url}}<br /><br />If the above URL does not work try copying and pasting it into your browser. If you continue to have problems, please feel free to contact us.<br/><br/>Regards,<br/>{{service_desk_name}}</p>',
        requester_subject_template: '{{portal_name}} user activation',
        agent_subject_template: '{{portal_name}} user activation'
      },
      EmailNotification::PASSWORD_RESET => {
        notification_type: EmailNotification::PASSWORD_RESET,
        account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        requester_notification: true,
        agent_notification: !Account.current.freshid_enabled?,
        agent_template: 'Hey {{agent.name_for_email}},<br /><br />
                  A request to change your password has been made.<br /><br />
                  To reset your password, click on the link below:<br />
                  <a href="{{password_reset_url}}">Click here to reset the password.</a> <br /><br />
                  If the above URL does not work, try copying and pasting it into your browser. Please feel free to contact us, if you continue to face any problems.<br /><br />
                  Regards,<br />{{service_desk_name}}<br /><br />{{mobile_url}}',
        requester_template: 'Hey {{contact.name_for_email}},<br /><br />
                  A request to change your password has been made.<br /><br />
                  To reset your password, click on the link below:<br />
                  <a href="{{password_reset_url}}">Click here to reset the password.</a> <br /><br />
                  If the above URL does not work, try copying and pasting it into your browser. Please feel free to contact us,if you continue to face any problems.<br /><br />
                  Regards,<br />{{service_desk_name}}<br /><br />{{mobile_url}}',
        requester_subject_template: "{{portal_name}} password reset instructions",
        agent_subject_template: "{{portal_name}} password reset instructions"
      },
      EmailNotification::AGENT_API_KEY_ENABLED => {
        notification_type: EmailNotification::AGENT_API_KEY_ENABLED,
        account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        requester_notification: false,
        agent_notification: true,
        agent_template: "<p>Hi {{agent.name_for_email}},<br /><br /> API key for your account {{agent.email}} has been <b>enabled</b>. You can access it from your profile settings.<br /><br />Thanks,<br />{{service_desk_name}}</p>",
        agent_subject_template: 'API key enabled in {{service_desk_name}}'
      },
      EmailNotification::AGENT_API_KEY_DISABLED => {
        notification_type: EmailNotification::AGENT_API_KEY_DISABLED,
        account_id: Account.current.id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        requester_notification: false,
        agent_notification: true,
        agent_template: "<p>Hi {{agent.name_for_email}},<br /><br /> API key for your account {{agent.email}} has been <b>disabled</b>. All subsequent API calls made with this API key will fail. To enable the API key, reach out to your administrator.<br /><br />Thanks,<br />{{service_desk_name}}</p>",
        agent_subject_template: 'API key disabled in {{service_desk_name}}'
      }
    }
  end

  def verify_inline_attachments(item, content_id)
    content = "\"cid:#{content_id}\""
    if item.is_a? Helpdesk::Ticket
      item.description_html.include?(content)
    elsif item.is_a? Helpdesk::Note
      item.body_html.include?(content) || item.full_text_html.include?(content)
    elsif item.is_a? Itil::Note
      item.body_html.include?(content)
    end
  end

  def check_for_auto_responders(model, headers)
    model.skip_notification = true if auto_responder?(headers)
  end

  def check_support_emails_from(model, user, account)
    model.skip_notification = true if user && account.support_emails.any? {|email| email.casecmp(user.email) == 0}
  end

  def auto_responder?(headers)
    headers.present? && check_headers_for_responders(Hash[JSON.parse(headers)])
  end

  def check_headers_for_responders header_hash
    (header_hash["Auto-Submitted"] =~ /auto-(.)+/i || header_hash["Precedence"] =~ /(bulk|junk|auto_reply)/i).present?
  end

	def attachment_exceeded_message size
		I18n.t('attachment_limit_failed_message', :size => number_to_human_size(size)).html_safe
	end

  def attachment_extension_message
    I18n.t('attachment_extension_invalid_message')
  end

  def large_email(time=nil)
    @large_email ||= (Time.now - (time || start_time)).to_i > REQUEST_TIMEOUT
  end

  def run_with_timeout error
    Timeout.timeout(MAX_PROCESSING_TIME, error) do
      yield
    end
  end

  def cleanup_attachments model
    if model.new_record?
      Rails.logger.info("Cleaning up attachments on ticket/note failure")
      model.attachments.destroy_all 
      model.inline_attachments.destroy_all if model.is_a?(Helpdesk::Ticket) || model.is_a?(Helpdesk::Note)
    end
  end

  def make_header(type, account_id = nil, email_type = nil, ticket_id = nil, note_id = nil, source = nil)
    headers = {
        "X-FD-Account-Id" => account_id,
        "X-FD-Type" => type
      }
    headers["X-FD-Ticket-Id"] = ticket_id if ticket_id
    headers["X-FD-Note-Id"] = note_id if note_id
    headers["X-SOURCE"] = source ? TicketConstants::OUTBOUND_EMAIL_SOURCES[source] : MONITORING
    headers["X-EMAIL-TYPE"] = email_type ? email_type : NOTIFICATION
    headers
  end

  def get_notification_type_text(account, notification_type, default_text = 'Email Notification')
    email_type_text = EmailNotification::TICKET_EMAIL_NOTIFICATION_TYPES.dig(notification_type)
    email_type_text || default_text
  end

  def private_note_present?(content)
    content.to_s.include?("private_note.#{AppConfig['base_domain'][Rails.env]}")
  end

  def batch_emails(recipients)
    recipients.in_groups_of(EmailHelper.batch_size, false) do |batch_receips|
      yield(batch_receips)
    end
    return nil
  end

  def batch_size
    Account.current&.custom_cc_limit || BATCHING_COUNT
  end

  def create_link(link_text, url)
    link_to(
      link_text,
      url,
      target: "_blank",
      rel: "noopener noreferrer"
    )
  end

  module_function :batch_emails, :batch_size
end
