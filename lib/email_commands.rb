# encoding: utf-8
module EmailCommands 

  include Itil::EmailCommands

  # Category configuration for email command examples based on cloud type
  CATEGORY_CONFIG = {
    esm: {
      category: "Benefits",
      sub_category: "Health Insurance",
      item_category: "Plan Change"
    },
    default: {
      category: "Hardware",
      sub_category: "Computer",
      item_category: "Macbook"
    }
  }.freeze

  def process_email_commands(ticket, user, email_config, email_param, note = nil)
    Rails.logger.info('Processing the email commands')
    content = email_param[:text] || Helpdesk::HtmlSanitizer.plain(email_param[:html])
    begin
      email_cmds_regex = get_email_cmd_regex(ticket.account)
      if email_cmds_regex && (content =~ email_cmds_regex)
        custom_ff_fields = {}
        email_cmds = $1.gsub("\\r","").gsub("\\n","").gsub(/[”“]/,'"').gsub("\n", "").gsub("\r", "") unless $1.blank?
        cmds = ActiveSupport::JSON.decode("{ #{email_cmds} }")
        cmds.each_pair do |cmd, value|
          begin
            cmd = cmd.downcase
            if respond_to?(cmd)
              send(cmd,ticket,value,user, note)
            else
              custom_field = get_custom_field(ticket.workspace, cmd)
              unless custom_field.blank?
                custom_field.custom_label? ? safe_send(custom_field.name, ticket, value, user, note) : custom_ff_fields[custom_field.name.to_sym] = value
              end
            end                
          rescue => e
            Rails.logger.error("Error occurred while processing email commands: #{e.message} - #{e.backtrace}")
            NewRelic::Agent.notice_error(e)
          end
        end
        ticket.custom_field = custom_ff_fields  unless custom_ff_fields.blank?
      end
    rescue => e
      Rails.logger.error("Error occurred while processing email commands: #{e.message} - #{e.backtrace}")
      NewRelic::Agent.notice_error(e)
    end
  end
  
  def get_email_cmd_regex(account)
    return @email_commands_regex if @email_commands_regex
    delimeter = account.account_additional_settings_from_cache.email_cmds_delimeter
    escaped_delimeter = Regexp.escape(delimeter)
    @email_commands_regex = Regexp.new("#{escaped_delimeter}(.*?)#{escaped_delimeter}", Regexp::IGNORECASE | Regexp::MULTILINE) if escaped_delimeter.present?
    @email_commands_regex
  end
  
  def source(ticket, value, user, note)
    #Accessing Private method here as non-translated values are required.
    source_choice = account.send(:ticket_sources_from_cache).detect { |s| s[:value].downcase == value.downcase } 
    ticket.source = source_choice[:choice_id] if permitted_source?(source_choice)
  end

  def type(ticket, value, user, note)
    ticket_types = ticket.account.ticket_types_from_cache.collect {|type| type.value}
    ticket.ticket_type = value if ticket_types.include?(value)
  end
  
  def status(ticket, value, user, note)
    status = Helpdesk::TicketStatus.status_keys_by_name(ticket.account)[value]  
    ticket.status = status unless status.blank?
  end
  
  def priority(ticket, value, user, note)
    priority_option = TicketConstants.priority_names.detect { |name| value.casecmp?(name.first) }
    ticket.priority = priority_option.last unless priority_option.blank?
  end

  def group(ticket, value, user, note)
    group = ticket.account.groups.find_by(name: value)
    ticket.group = group unless group.nil?
    ticket.group = nil if value && (value.casecmp("none") == 0)
  end

  def action(ticket,value,user, note)
    if !note.nil? && (value == "note")
      note.private = true
      note.source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"]
    end
  end
  
  def agent(ticket, value, user, note)
    if value && (value.casecmp("me") == 0)
      responder = user
    else
      responder = ticket.account.technicians.find_by_name(value)
      if responder.nil?
        responder = ticket.account.user_emails.user_for_email(value)
      end
    end
    ticket.responder = responder if responder && responder.agent? && !responder.deactivated_agent?
    ticket.responder = nil if value && (value.casecmp("none") == 0)
  end

  def urgency(ticket, value, user, note)
    urgency_option = TicketConstants.urgency_names.detect { |name| value.casecmp?(name.first) }
    ticket.urgency = urgency_option.last if urgency_option.present?
  end

  def impact(ticket, value, user, note)
    impact_option = TicketConstants.impact_names.detect { |name| value.casecmp?(name.first) }
    ticket.impact = impact_option.last if impact_option.present?
  end

  def category(ticket, value, user, note)
    ticket.category = value if value
  end

  def subcategory(ticket, value, user, note)
    ticket.sub_category = value if value
  end

  def item(ticket, value, user, note)
    ticket.item_category = value if value
  end

  private

  def permitted_source?(source_choice)
    !(source_choice.blank? || source_choice.alerts?)
  end

  def get_custom_field(account, cmd)
    account.all_ticket_custom_fields(exclude_archived: true).detect { |field| field.label.casecmp(cmd) == 0 }
  end
end
