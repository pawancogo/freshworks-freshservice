class Integrations::ObjectMapper
  include ::Ticket::TicketField::TicketStatus
  include Integrations::AttachmentsHelper
  include ActionView::Helpers::TextHelper
  include WhiteListHelper
  include Utils::Unhtml

  TEXT_CODER = HTMLEntities.new

  def initialize(installed_app = nil)
    return unless installed_app
    @jira_issue = Integrations::JiraIssue.new(installed_app)
    @installed_app = installed_app
  end

  def map_it(account_id, mapper_name, data, convertion_type=:theirs_to_ours, stages = [:fetch, :map, :update], status_mapping = nil)
    Rails.logger.debug "map_it #{mapper_name}, data #{data}, convertion_type: #{convertion_type}, stages: #{stages}"
    mapper_config = Integrations::ObjectMapper::clone(MAPPER_CONFIGURATIONS[mapper_name.to_sym]) || {}
    if data.respond_to?(:account_id)
      data.account_id = account_id
    elsif data.is_a? Hash
      data["account_id"] = account_id
    end
    data_hash = {:input => data, :status_mapping => status_mapping, :mapper_name => mapper_name} 
    stages.each {|s|
      config = mapper_config[s]
      self.send(s, data_hash, config, convertion_type) unless config.blank?
      Rails.logger.debug "=========== After #{s} for #{mapper_name}: data_hash #{data_hash.inspect} =========="
    }
    data_hash[:to_entity]
  end

  private
    def fetch(data_hash, fetch_config, convertion_type)
      #Fetching
      ours_fetch_config = fetch_config[:ours]
      theirs_fetch_config = fetch_config[:theirs]
      input = data_hash[:input]

      ours_entity = invoke_handler(ours_fetch_config[:handler], input, ours_fetch_config)
      theirs_entity = theirs_fetch_config.blank? ? input : invoke_handler(theirs_fetch_config[:handler], input, theirs_fetch_config)
      if convertion_type == :theirs_to_ours
        data_hash[:from_entity] = theirs_entity
        data_hash[:to_entity] = ours_entity
      else
        data_hash[:from_entity] = ours_entity
        data_hash[:to_entity] = theirs_entity
      end
    end

    def map(data_hash, map_configs, convertion_type)
      #Mapping
      from_entity = data_hash[:from_entity]
      to_entity = data_hash[:to_entity]
      from_entity = data_hash[:input] if from_entity.blank?
      map_configs.each {|map_config|
        ftt = convertion_type.to_s.split("_to_")
        from_meth = map_config[ftt[0].to_sym]
        to_meth = map_config[ftt[1].to_sym]
        convertion_config = map_config["#{convertion_type}".to_sym]
        set_data = from_entity
        if convertion_config.blank?
          unless from_meth.blank?
            if from_entity.class == Hash
              meths = from_meth.split(".")
              meths.each{|m|
                set_data = set_data[m]
              }
            else
              set_data = from_entity.send(from_meth)
            end
          end
        else
          handler = convertion_config[:handler] || :template_convert
          set_data = invoke_handler(handler, set_data, convertion_config, data_hash, convertion_type)
        end
        if to_entity.class == Hash
          to_entity[to_meth] = set_data
        elsif !to_meth.nil? and to_entity.respond_to?(to_meth)
          to_entity.send(to_meth+"=", set_data)
        else
          data_hash[:to_entity] = set_data
        end
      }
    end

    def update(data_hash, update_config, convertion_type)
      to_entity = data_hash[:to_entity]
      return if to_entity.blank?
      update_config[:integration_user] = @usr if verify_integration_user(data_hash)
      if to_entity.class.name == "Helpdesk::Note" && to_entity && to_entity.note_body && to_entity.note_body.body.is_a?(String)
        attachments_processor(data_hash, to_entity, to_entity.note_body.body) if to_entity.notable_type.present?
        to_entity.note_body.body = update_note_content(to_entity.note_body.body)
        to_entity.note_body.body_html = build_note_body_html(to_entity.note_body.body)
      elsif to_entity.class.name == "Itil::Note" && to_entity && to_entity.body.is_a?(String)
        attachments_processor(data_hash, to_entity, to_entity.body) if to_entity.notable_type.present?
        to_entity.body = update_note_content(to_entity.body)
        to_entity.body_html = build_note_body_html(to_entity.body)
      end
      to_entity.user = @usr if @usr && to_entity.try(:user)
      convertion_handler = update_config["#{convertion_type}_handler".to_sym]
      invoke_handler(convertion_handler, to_entity, update_config)
    end

    def invoke_handler(handler_name, data, config, data_hash = {}, convertion_type = nil)
      ours_handler_config = HANDLERS[handler_name]
      ours_handler = ours_handler_config[:clazz].constantize.new
      if convertion_type == :ours_to_theirs && ours_handler_config[:method] == :template_convert
        ours_handler.instance_variable_set('@installed_app', @installed_app) if !@installed_app.nil?
        data = ours_handler.send(ours_handler_config[:method], data, config, data_hash[:status_mapping], convertion_type, data_hash[:mapper_name])
        @inline_attachment_ids = ours_handler.instance_variable_get(:@inline_attachment_ids)
        data
      elsif ours_handler_config[:method] == :map_field
        ours_handler.send(ours_handler_config[:method], data, config, data_hash[:status_mapping], convertion_type)
      else
        ours_handler.send(ours_handler_config[:method], data, config)
      end
    end

    def verify_integration_user(data_hash)
      return false unless ( data_hash[:to_entity].class.name.include?('Note'.freeze) && data_hash.dig(:input, 'webhookEvent') == 'comment_created'.freeze ) ? data_hash.dig(:input, 'comment', 'author', 'emailAddress').nil? : data_hash.dig(:input, 'user', 'emailAddress').nil?
      @usr = Account.current.users.find_by(email: @installed_app.configs[:inputs][:integration_user]) unless @installed_app.configs[:inputs][:integration_user].nil?
      true if @usr
    end

    def self.clone(obj)
      Marshal.load(Marshal.dump(obj))
    end

    def build_note_body_html(body)
      safe_body = TEXT_CODER.encode(body.gsub(/\n/, '<br />'), :decimal)
      body_html = body_html_with_formatting(safe_body)
      TEXT_CODER.decode(body_html)
    end

  ticket_remote_id_local_type_conditions = ["integrated_resources.remote_integratable_id=? and integrated_resources.local_integratable_type=?", "{{issue.key}}", "Helpdesk::Ticket"]
  problem_remote_id_local_type_conditions = ["integrated_resources.remote_integratable_id=? and integrated_resources.local_integratable_type=?", "{{issue.key}}", "Itil::Problem"]
  change_remote_id_local_type_conditions = ["integrated_resources.remote_integratable_id=? and integrated_resources.local_integratable_type=?", "{{issue.key}}", "Itil::Change"]
  release_remote_id_local_type_conditions = ["integrated_resources.remote_integratable_id=? and integrated_resources.local_integratable_type=?", "{{issue.key}}", "Itil::Release"]

  generic_config = {
        :fetch => {:ours => {
            :handler=>:db_fetch,
            :entity=>Helpdesk::Note,
            :create_if_empty=>true
          }
        },
        :map=>[
          {:ours=>"note_body", :theirs_to_ours=>{:handler=>:db_fetch, :create_if_empty=>true, :entity=>Helpdesk::NoteBody,
                          :create_params => {:body => "JIRA comment {{notification_cause}} # {{comment.id}}:\n {{comment.body}}\n", 
                          :account_id => "{{account_id}}"}}}, 
          {:ours=>"user", :theirs_to_ours=>{:handler=>:db_fetch, :use_if_empty=>"admin", :entity=>User, :using=>{:conditions=>["email=?", "{{comment.author.emailAddress}}"]}}},

          {:ours=>"source", :theirs_to_ours=>{:handler=>:static_value, :value=>Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["note"]}},
          {:ours=>"private", :theirs_to_ours=>{:handler=>:static_value, :value=>true}},
          {:ours=>"notable", :theirs_to_ours=>{:handler=>:db_fetch, :entity=>Helpdesk::Ticket, 
                        :using=>{:select=>"helpdesk_tickets.*", :joins=>"INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=helpdesk_tickets.id", 
                        :conditions=> ticket_remote_id_local_type_conditions}}},
          {:ours=>"account_id", :theirs_to_ours=>{:value=>"{{account_id}}"}},
          {:ours=>"disable_observer", :theirs_to_ours=>{:handler=>:static_value, :value=>true}}
        ], 
        :update=>{:theirs_to_ours_handler=>:db_save}
      }
  PRIVATE_NOTE_CONFIG = clone(generic_config)
  # PRIVATE_NOTE_CONFIG[:map].push({:ours=>"body_html",:theirs_to_ours=> {:value => "<div>JIRA comment {{notification_cause}} # {{comment.id}}:<br/> {{comment.body}} <br/></div>"}})
  PRIVATE_NOTE_CONFIG[:map].push({:ours=>"to_emails",:theirs_to_ours=> {:handler=>:db_fetch, :entity=>User, :data_type => "String",:field_type => "email", 
                         :using=>{:select=>"users.email,users.helpdesk_agent",
                                  :joins=>"INNER JOIN helpdesk_tickets INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=helpdesk_tickets.id and  helpdesk_tickets.responder_id = users.id 
                                  and users.account_id = helpdesk_tickets.account_id",
                                  :conditions=>ticket_remote_id_local_type_conditions}}})
  STATUS_AS_PRIVATE_NOTE_CONFIG = clone(generic_config)
  STATUS_AS_PRIVATE_NOTE_CONFIG[:map][0][:theirs_to_ours][:create_params] = {:body => "JIRA issue status changed to {{issue.fields.status.name}}.\n"}
  STATUS_AS_PRIVATE_NOTE_CONFIG[:map][1][:theirs_to_ours][:using] = {:conditions=>["email=?", "{{user.emailAddress}}"]}

  STATUS_AS_PRIVATE_NOTE_CONFIG[:map].push({:ours=>"to_emails",:theirs_to_ours=> {:handler=>:db_fetch, :entity=>User, :data_type => "String",:field_type => "email",
                         :using=>{:select=>"users.email,users.helpdesk_agent",
                                  :joins=>"INNER JOIN helpdesk_tickets INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=helpdesk_tickets.id and  helpdesk_tickets.responder_id = users.id 
                                  and users.account_id = helpdesk_tickets.account_id",
                                  :conditions=>ticket_remote_id_local_type_conditions}}})
  PUBLIC_NOTE_CONFIG = clone(generic_config)
  PUBLIC_NOTE_CONFIG[:map][3][:theirs_to_ours][:value] = false
  # PUBLIC_NOTE_CONFIG[:map].push({:ours=>"body_html",:theirs_to_ours=> {:value => "<div>JIRA comment {{notification_cause}} # {{comment.id}}:<br/> {{comment.body}} <br/></div>"}})
  STATUS_AS_PUBLIC_NOTE_CONFIG = clone(generic_config)
  STATUS_AS_PUBLIC_NOTE_CONFIG[:map][0][:theirs_to_ours][:create_params] = {:body => "JIRA issue status changed to {{issue.fields.status.name}}.\n"}
  STATUS_AS_PUBLIC_NOTE_CONFIG[:map][1][:theirs_to_ours][:using] = {:conditions=>["email=?", "{{user.emailAddress}}"]}
  STATUS_AS_PUBLIC_NOTE_CONFIG[:map][3][:theirs_to_ours][:value] = false

  REPLY_CONFIG = clone(generic_config)
  REPLY_CONFIG[:map][2][:theirs_to_ours][:value] = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN["email"] #source
  REPLY_CONFIG[:map][3][:theirs_to_ours][:value] = false #private
  REPLY_CONFIG[:map][0][:theirs_to_ours][:create_params][:full_text] = "JIRA comment {{notification_cause}} # {{comment.id}}:\n {{comment.body}}\n"
  
  # REPLY_CONFIG[:map].push({:ours=>"body_html",:theirs_to_ours=> {:value => "<div>JIRA comment {{notification_cause}} # {{comment.id}}:<br/> {{comment.body}} <br/></div>"}})
  
  MAPPER_CONFIGURATIONS = {
      :add_private_note_in_fd => PRIVATE_NOTE_CONFIG,
      :add_public_note_in_fd => PUBLIC_NOTE_CONFIG,
      :add_status_as_private_note_in_fd => STATUS_AS_PRIVATE_NOTE_CONFIG,
      :add_status_as_public_note_in_fd => STATUS_AS_PUBLIC_NOTE_CONFIG,
      :send_reply_in_fd => REPLY_CONFIG,
      :update_status_in_fd => {
        :fetch => {:ours => {
            :handler=>:db_fetch,
            :entity=>Helpdesk::Ticket,
            :using=>{:select=>"helpdesk_tickets.*", :joins=>"INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=helpdesk_tickets.id", 
            :conditions=> ticket_remote_id_local_type_conditions}
          }
        },
        :map=>[
          {:ours=>"status", :theirs_to_ours=>{:handler=>:map_field, :value=>"{{issue.fields.status.name}}", :mapping_values=>{
                      "Resolved"=>RESOLVED,
                      "Closed"=>CLOSED,
                      "Default" => OPEN,
                      "In Progress" => PENDING}
                    }},
          {:ours=>"disable_observer", :theirs_to_ours=>{:handler=>:static_value, :value=>true}}
        ], 
        :update=>{:theirs_to_ours_handler=>:db_save}
      },
      :add_comment_in_jira => {:map => [{:ours_to_theirs=>{:value=>"Note added by {{helpdesk_note.commenter.name}} in #{AppConfig["app_name"]}:\n {{helpdesk_note.body_text}}\n"}}]},
      :add_status_as_comment_in_jira => {:map => [{:ours_to_theirs=>{:value=>"#{AppConfig["app_name"]} ticket status changed to : {{helpdesk_ticket.status}}"}}]},
      :update_jira_status => {:map => [{:ours_to_theirs=>{:handler=>:map_field, :value=>"{{helpdesk_ticket.status_id}}", :mapping_values=>{
                      "Default"=>"Reopen Issue",
                      "Resolved"=>"Resolve Issue",
                      "Closed"=>"Close Issue",
                      "Pending" => "Start Progress"}
                    }}]}
    }
    MAPPER_CONFIGURATIONS[:update_status_in_problem] = clone(MAPPER_CONFIGURATIONS[:update_status_in_fd])
    MAPPER_CONFIGURATIONS[:update_status_in_problem][:fetch][:ours][:entity] = Itil::Problem
    MAPPER_CONFIGURATIONS[:update_status_in_problem][:fetch][:ours][:using] = {:select=>"itil_problems.*", :joins=>"INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=itil_problems.id",
                                                                               :conditions=> problem_remote_id_local_type_conditions}

    MAPPER_CONFIGURATIONS[:update_status_in_change] = clone(MAPPER_CONFIGURATIONS[:update_status_in_fd])
    MAPPER_CONFIGURATIONS[:update_status_in_change][:fetch][:ours][:entity] = Itil::Change
    MAPPER_CONFIGURATIONS[:update_status_in_change][:fetch][:ours][:using] = {:select=>"itil_changes.*", :joins=>"INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=itil_changes.id",
                                                                               :conditions=> change_remote_id_local_type_conditions}

    MAPPER_CONFIGURATIONS[:update_status_in_release] = clone(MAPPER_CONFIGURATIONS[:update_status_in_fd])
    MAPPER_CONFIGURATIONS[:update_status_in_release][:fetch][:ours][:entity] = Itil::Release
    MAPPER_CONFIGURATIONS[:update_status_in_release][:fetch][:ours][:using] = {:select=>"itil_releases.*", :joins=>"INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=itil_releases.id",
                                                                               :conditions=> release_remote_id_local_type_conditions}

    MAPPER_CONFIGURATIONS[:add_public_note_in_fd][:map][4][:theirs_to_ours][:using][:conditions] = ticket_remote_id_local_type_conditions
    MAPPER_CONFIGURATIONS[:add_private_note_in_fd][:map][4][:theirs_to_ours][:using][:conditions] = ticket_remote_id_local_type_conditions

    ITIL_NOTE_GENERIC_CONFIGURATIONS = {
        :fetch => {:ours => {
            :handler=>:db_fetch,
            :entity=>Itil::Note,
            :create_if_empty=>true
          }
        },
        :map=>[
          {:ours=>"body", :theirs_to_ours=>{ :value => "JIRA comment {{notification_cause}} # {{comment.id}}:\n {{comment.body}}\n"}}, 
          {:ours=>"user", :theirs_to_ours=>{:handler=>:db_fetch, :use_if_empty=>"admin", :entity=>User, :using=>{:conditions=>["email=?", "{{comment.author.emailAddress}}"]}}},
          {:ours=>"notable", :theirs_to_ours=>{:handler=>:db_fetch, :entity=>Itil::Problem, 
                        :using=>{:select=>"itil_problems.*", :joins=>"INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=itil_problems.id", 
                        :conditions=> problem_remote_id_local_type_conditions}}},
          {:ours=>"account_id", :theirs_to_ours=>{:value=>"{{account_id}}"}},
          {:ours=>"disable_observer", :theirs_to_ours=>{:handler=>:static_value, :value=>true}}
        ], 
        :update=>{:theirs_to_ours_handler=>:db_save}
      }
    PUBLIC_NOTE_ATTRIBUTE_VALUE = { ours: 'private'.freeze, theirs_to_ours: { handler: :static_value, value: false }}
    MAPPER_CONFIGURATIONS[:add_note_in_problem] = clone(ITIL_NOTE_GENERIC_CONFIGURATIONS)
    MAPPER_CONFIGURATIONS[:add_note_in_change] = clone(ITIL_NOTE_GENERIC_CONFIGURATIONS)
    MAPPER_CONFIGURATIONS[:add_note_in_change][:map][2]= {:ours=>"notable", :theirs_to_ours=>{:handler=>:db_fetch, :entity=>Itil::Change, 
                                                                                              :using=>{:select=>"itil_changes.*", :joins=>"INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=itil_changes.id", 
                                                                                                      :conditions=> change_remote_id_local_type_conditions}}}

    MAPPER_CONFIGURATIONS[:add_public_note_in_change] = clone(MAPPER_CONFIGURATIONS[:add_note_in_change])
    MAPPER_CONFIGURATIONS[:add_public_note_in_change][:map].push(PUBLIC_NOTE_ATTRIBUTE_VALUE)


    MAPPER_CONFIGURATIONS[:add_note_in_release] = clone(ITIL_NOTE_GENERIC_CONFIGURATIONS)
    MAPPER_CONFIGURATIONS[:add_note_in_release][:map][2] = {:ours=>"notable", :theirs_to_ours=>{:handler=>:db_fetch, :entity=>Itil::Release, 
                                                                                               :using=>{:select=>"itil_releases.*", :joins=>"INNER JOIN integrated_resources ON integrated_resources.local_integratable_id=itil_releases.id", 
                                                                                                        :conditions=> release_remote_id_local_type_conditions}}}

    
    STATUS_AS_PUBLIC_ITIL_NOTE_CONFIG = clone(ITIL_NOTE_GENERIC_CONFIGURATIONS)
    STATUS_AS_PUBLIC_ITIL_NOTE_CONFIG[:map][0][:theirs_to_ours] = {:value => "JIRA issue status changed to {{issue.fields.status.name}}.\n"}
    STATUS_AS_PUBLIC_ITIL_NOTE_CONFIG[:map][1][:theirs_to_ours][:using] = {:conditions=>["email=?", "{{user.emailAddress}}"]}
    
    MAPPER_CONFIGURATIONS[:add_status_as_note_in_problem] = clone(STATUS_AS_PUBLIC_ITIL_NOTE_CONFIG)

    MAPPER_CONFIGURATIONS[:add_status_as_note_in_change] = clone(STATUS_AS_PUBLIC_ITIL_NOTE_CONFIG)
    MAPPER_CONFIGURATIONS[:add_status_as_note_in_change][:map][2] = clone(MAPPER_CONFIGURATIONS[:add_note_in_change][:map][2])

    MAPPER_CONFIGURATIONS[:add_status_as_public_note_in_change] = clone(MAPPER_CONFIGURATIONS[:add_status_as_note_in_change])
    MAPPER_CONFIGURATIONS[:add_status_as_public_note_in_change][:map].push(PUBLIC_NOTE_ATTRIBUTE_VALUE)

    MAPPER_CONFIGURATIONS[:add_status_as_note_in_release] = clone(STATUS_AS_PUBLIC_ITIL_NOTE_CONFIG)
    MAPPER_CONFIGURATIONS[:add_status_as_note_in_release][:map][2] = clone(MAPPER_CONFIGURATIONS[:add_note_in_release][:map][2])
  HANDLERS = {
    :db_fetch=>{
      clazz: "Integrations::Mapper::DbHandler",
      :method=>:fetch
    },
    :hash_fetch=>{
      :clazz=>"Integrations::Mapper::HashHandler",
      :method=>:fetch
    },
    :db_save=>{
      clazz: "Integrations::Mapper::DbHandler",
      :method=>:save
    },
    :template_convert=>{
      :clazz=>"Integrations::Mapper::GenericMapper",
      :method=>:template_convert
    },
    :map_field=>{
      :clazz=>"Integrations::Mapper::GenericMapper",
      :method=>:map_field
    },
    :static_value=>{
      :clazz=>"Integrations::Mapper::GenericMapper",
      :method=>:static_value
    }
  }
end


#             {:theirs=>"status", :ours=>"status", 
#                     :theirs_to_ours_mapping=>{
#                       "Default"=>OPEN,
#                       "Resolved"=>RESOLVED,
#                       "Closed"=>CLOSED
#                     }
#             }, {:theirs=>"priority", :ours=>"priority", 
#                     :theirs_to_ours_mapping=>{
#                       "Default"=>PRIORITY_KEYS_BY_TOKEN[:low],
#                       "Blocker"=>PRIORITY_KEYS_BY_TOKEN[:urgent],
#                       "Critical"=>PRIORITY_KEYS_BY_TOKEN[:high],
#                       "Major"=>PRIORITY_KEYS_BY_TOKEN[:high],
#                       "Minor"=>PRIORITY_KEYS_BY_TOKEN[:medium],
#                       "Trivial"=>PRIORITY_KEYS_BY_TOKEN[:low]
#                     }
#             }, {:theirs=>"status", :ours=>"body", 
#                     :theirs_to_ours_mapping=>{
#                       "Default"=>OPEN,
#                       "Resolved"=>RESOLVED,
#                       "Closed"=>CLOSED
#                     }
