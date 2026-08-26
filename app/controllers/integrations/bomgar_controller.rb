class Integrations::BomgarController < ApplicationController
  skip_before_action :check_privilege, :verify_authenticity_token
  before_action :check_process_event, only: [:session_end]

  BOMGAR_CONSTANTS ={
    :session_end => "support_conference_end",
    :chat => "chat message",
    :work_note => "session note added",
    :bomgar => "bomgar",
    :customer => "customer",
    :representative => "representative"
  }

  def session_end
    bomgar_inputs = @bomgar_app.configs[:inputs]
    ticket_id = params["external_key"].to_i if params["external_key"]
    account_id = current_account.id
    ticket = current_account.tickets.find_by(display_id: ticket_id)
    begin 
      response = HTTParty.get("https://#{bomgar_inputs["bomgar_url"]}/api/reporting?username=#{URI::DEFAULT_PARSER.escape bomgar_inputs["user_name"]}&password=#{URI::DEFAULT_PARSER.escape @bomgar_app.configsdecrypt_password}&generate_report=SupportSession&lsid=#{params["lsid"]}", {timeout: 10});
    rescue Timeout::Error,Errno::ETIMEDOUT => e
      NewRelic::Agent.notice_error(e,{:account_id => current_account.id,:bomgar_url => bomgar_inputs["bomgar_url"] })
    rescue HTTParty::ResponseError => e
      Rails.logger.error "5xx error in reaching out to customer's bomgar instance. Account_id: #{current_account.id}. \nException: #{e.message}"
      head :unprocessable_entity and return
    rescue SocketError => e
      @bomgar_app.destroy
      NewRelic::Agent.notice_error(e,{:account_id => current_account.id,:bomgar_url => bomgar_inputs["bomgar_url"] })
      args = {  from: Helpdesk::EMAIL[:requester_from_address],
                to: Helpdesk::EMAIL[:from],
                cc: '',
                subject: "Integration error: Bomgar Integration has been disabled for #{current_account.full_domain}",
                content: "<p>Bomgar integration is disabled due to invalid configuration in the integration settings page</p>
                          <p>Account id : #{current_account.id} </p>
                          <p>Full domain : #{current_account.full_domain}</p> 
                          <p>Contact email: #{current_account.admin_email}</p>
                          <p>Bomgar URL : #{bomgar_inputs["bomgar_url"]}</p>" 
              }
      CustomMailer.post(args).deliver_custom
    end
    
    render_success and return if response.blank? || (!response.parsed_response.is_a? Hash) || response.key?("error")

    bomgar_session = response["session_list"]["session"]
    # match_agent_name(bomgar_session["rep_list"]["representative"]["public_display_name"])
    
    if bomgar_session["custom_attributes"]
      custom_attr = bomgar_session["custom_attributes"]["custom_attribute"] 
      agent_id = get_custom_attribute(custom_attr,"agent_id")
      requester_id = get_custom_attribute(custom_attr,"requester_id")
    end
    
    begin
      if ticket.present?
        create_note(ticket,bomgar_session,agent_id)
      else
        create_ticket(bomgar_session,requester_id)
      end
    rescue Exception => e
      NewRelic::Agent.notice_error(e) 
    end

    render_success
  end

  private

    def check_process_event
      @bomgar_app = current_account.installed_applications.with_name("bomgar").first
      render_success unless (@bomgar_app.present? && params["event"] == BOMGAR_CONSTANTS[:session_end])
    end

    def render_success
      render :json => {:status => "Success" }
    end

    def get_custom_attribute(attr_list,attr_name)
      if attr_list.is_a?(Hash)
        attribute = attr_list if attr_list["code_name"] == attr_name
      else
        attribute = attr_list.detect{|cust_attr| cust_attr["code_name"] == attr_name}
      end
      get_content(attribute)
    end

    def get_content(attribute)
      attribute["__content__"] if attribute
    end

    def get_type(attribute)
      attribute["type"] if attribute
    end

    def create_ticket(bomgar_session,requester_id)
      unless requester_id
        requester = get_requester(bomgar_session)
        requester_id = requester.id
      else
        requester = current_account.users.find requester_id
      end
      
      ticket_hash ={
          :source => TicketConstants::SOURCE_KEYS_BY_TOKEN[:chat],
          :subject  => ticket_subject(bomgar_session,requester),
          :requester_id => requester_id,
          :ticket_body_attributes => { :description_html => create_note_content(bomgar_session) }
      }

      ticket = current_account.tickets.build(ticket_hash) 
      ticket.save_ticket!
    end

    #System user return and Else part is for cases which are not initiated from Freshservice  
    def get_requester(bomgar_session)
      name = "#{get_primary_customer(bomgar_session)}"
      if(name.include? "[Pinned]")
        ci_hostname = name.gsub("[Pinned]","").strip
        ci = current_account.config_items.active.filter_by_ci_type(:hardware).joins(:cmdb_ci_level_1_field).where(["cmdb_ci_level_1_fields.string_ci_50 = ?",ci_hostname]).select("user_id").first
        requester = ci.user if ci
        requester ||= current_account.system_user_from_cache
      else
        requester = current_account.users.where(["coalesce(concat(name,' ',string_uc02), name) = ? and phone = ?",name,123]).select("id,name,user_role").first
        requester ||= create_requester(name)
      end
      requester
    end

    def create_requester(name)
      create_params = {name: name, phone: 123, description: "This user was created because of a Bomgar instance." }
      requester = UserCreateService.new({user_params: create_params}).call
      requester
    end

    def create_note(ticket,bomgar_session,agent_id)
      
      note = ticket.notes.build(
          :note_body_attributes => {:body_html => create_note_content(bomgar_session)},
          :source => Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"],
          :account_id => current_account.id,
          :user_id => agent_id || ticket.responder_id
      )
      note.save_note!
    end

    def create_note_content(bomgar_session)
      events_list = bomgar_session["session_details"]["event"]
      chats,work_notes = get_chat_note_content(events_list)
      system_info = system_info_template(system_info_hash(bomgar_session))
      note_body = note_body_template(bomgar_session,chats,work_notes,system_info)
      note_body
    end

    def ticket_subject(bomgar_session,requester)
      customer = bomgar_session["customer_list"]["customer"]
      if customer["info"]["details"]
        "#{customer["info"]["details"]}" 
      elsif requester.system_user?
        "Chat with #{get_primary_customer(bomgar_session)}"
      else
        "Chat with #{requester.name}" 
      end
    end

    def get_primary_customer(bomgar_session)
      get_content(bomgar_session["primary_customer"])
    end

    def get_chat_note_content(events)
      chat_content = ""
      note_content = ""
      events.each do |event|
        chat_content << chat_template(chat_hash(event)) if chat? event
        note_content << work_note_template(note_hash(event)) if work_note? event
      end
      return chat_content,note_content
    end

    def chat?(event)
      event.has_key?("event_type") && event["event_type"].downcase == BOMGAR_CONSTANTS[:chat] && 
      event["body"] && (get_content (event["performed_by"])).downcase != BOMGAR_CONSTANTS[:bomgar]
    end

    def work_note?(event)
      event.has_key?("event_type") && event["event_type"].downcase == BOMGAR_CONSTANTS[:work_note] && event["body"]
    end

    def chat_hash(chat)
    {
      :from => "#{get_content chat["performed_by"]}",
      :to => "#{get_content chat["destination"]}",
      :user_type => "#{get_type chat["performed_by"]}",
      :date =>  DateTime.strptime("#{chat["timestamp"]}",'%s').in_time_zone(current_account.time_zone).
      strftime("%I:%M %p"),
      :body => chat["body"]
    }  
    end

    def note_hash(note)
    {
      :body => note["body"]
    }  
    end

    def system_info_hash(bomgar_session)
      customer = bomgar_session["customer_list"]["customer"]
      system_info ={
        :public_ip => customer["public_ip"],
        :private_ip => customer["private_ip"],
        :hostname => customer["hostname"]
      }
      system_info.merge!(:os => customer["os"].gsub("Click-To-Chat","")) if customer["os"]
      system_info
    end

    def note_body_template(bomgar_session,chats,work_notes,system_info)
      primary_rep =  get_content(bomgar_session["primary_rep"])
      primary_customer = get_primary_customer(bomgar_session)
      

      start_time = DateTime.parse("#{get_content bomgar_session["start_time"]}").
        in_time_zone(current_account.time_zone).strftime("%D %I:%M %p")

      end_time = DateTime.parse("#{get_content bomgar_session["end_time"]}").
        in_time_zone(current_account.time_zone).strftime("%D %I:%M %p")

      note_body = %(<div>)
      note_body << %(#{chat_header(chats,primary_rep,primary_customer)} <br />) if chats.present?
      note_body << %(
          <b>#{bomgar_translate("header")}</b> :<br />
          <b>#{bomgar_translate("session_id")}</b> : #{bomgar_session["lsid"]} <br />
          <b>#{bomgar_translate("start_time")}</b> : #{start_time} <br />
          <b>#{bomgar_translate("end_time")}</b> : #{end_time} <br />
          <b>#{bomgar_translate("session_duration")}</b> : #{bomgar_session["duration"]} <br />
          <b>#{bomgar_translate("agent")}</b> : #{primary_rep} <br />
          <b>#{bomgar_translate("requester")}</b> : #{primary_customer} <br />
        </div>
        <br/>
      )
      note_body << %(<div><b>#{bomgar_translate("work_notes")}</b> : #{work_notes} <br /></div>) if work_notes.present?
      note_body << %(<div><b>#{bomgar_translate("system_info")}</b> : <br/>#{system_info} <br /></div>) if system_info.present?
      
      note_body

    end

    def bomgar_translate(translate_name)
      t("integrations.bomgar.note." << translate_name)
    end


    def work_note_template(work_note)
      %(<hr><div>
          #{work_note[:body]} </br>
        </div><hr>
       )
    end

    def chat_header(chat_content,rep,customer)
      %(<div class='conversation_wrap'><div style='padding:0 
        0 10px 10px'>Created via Bomgar. Conversation between #{rep} and #{customer}.
        </div><table style='width:100%; font-size:12px; border-spacing:0px; margin:0; 
        border-collapse: collapse;'>#{chat_content}</table></div>)
    end

    def chat_template(chat)
      %(
      <tr style="vertical-align:top; border-top: 1px solid #eee; #{chat_class(chat[:user_type])}" >
        <td style="padding:10px; width:50px; border:0">
        <div style="#{chat_icon_class(chat[:user_type])} width: 30px;margin:0;height: 30px;border-radius: 4px;padding-top: 7px;color: #fff;padding-left: 3px;font-size: 18px;font-weight: 300;">
          #{chat[:from].gsub("[Pinned] ","").upcase[0]}
        </div>
        </td>
        <td style="padding:10px 0; width: 80%; border:0">
        <b style="color:#666;">#{chat[:from]}</b>
        <p style="margin:2px 0 0 0; line-height:18px; color:#777;">#{chat[:body]}</p>
        </td>
        <td style="padding:10px; font-size:10px; color:#aaa; text-align:right; min-width:50px; border:0">#{chat[:date]}</td>
      </tr>
      )
    end

    def chat_class(type)
      if type.downcase == BOMGAR_CONSTANTS[:customer]
        "background:#fcfeff;"
      else
        "background:#f8f8f8;"
      end
    end

    def chat_icon_class(type)
      if type.downcase == BOMGAR_CONSTANTS[:customer]
        "background: #eadbc5;"
      else
        "background: #b8b4b2;"
      end
    end


    def system_info_template(system_info)
      %(
        <div>
          <b>Public IP : </b>#{system_info[:public_ip]}<br/>
          <b>Private IP : </b>#{system_info[:private_ip]}<br/>
          <b>Hostname : </b>#{system_info[:hostname]}<br/>
          <b>Operating System : </b>#{system_info[:os]}<br/>
        </div>
       )
    end

end