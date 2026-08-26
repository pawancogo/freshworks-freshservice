# encoding: utf-8
module Ticket::TicketActions
  
  include ::Ticket::TicketField::TicketStatus
  include ParserUtil
  include ExportCsvUtil
  include Helpdesk::ToggleEmailNotification
  include CloudFilesHelper
  include BusinessRules::ExecControllerMethods
  include Ticket::TicketParamsWhitelisting
  include Search::UserSearch
  def get_ticket_params(cc_emails)
    # using to_hash + rescue instead of permit as we would want to use strong parameters more cleanly.
    ticket_params = (params[:helpdesk_ticket].to_hash rescue {}).merge(cc_email: {cc_emails: cc_emails , fwd_emails: [], reply_cc: cc_emails.dup, tkt_cc: cc_emails.dup})
    ticket_params = ticket_params.merge(department_id: current_portal.department_id) if !current_portal.main_portal && params[:helpdesk_ticket][:department_id].blank?
    ticket_params[:source_portal_id] = params[:source_portal_id] if params[:source_portal_id].present?
    ticket_params[:requester_portal_selection] = params[:requester_portal_selection] if params[:requester_portal_selection].present?
    ticket_params
  end

  # rubocop:disable PerceivedComplexity, CyclomaticComplexity
  def create_the_ticket(need_captcha = nil, skip_notifications = nil)
    cc_emails = @cc_email_list || fetch_valid_emails(params[:cc_emails])
    return false unless validate_cc_emails(cc_emails, @ticket)

    set_default_values
    # The below is_native_mobile? check is valid for iPhone app version 1.0.0 and Android app update 1.0.3
    # Once substantial amout of users have upgraded from these version, we need to remove 
    # 1. json format in create method in lib/support_ticket_controller_method.rb
    # 2. is_native_mobile? check in create method in lib/helpdesk/ticket_actions.rb
    return false if need_captcha && !(current_user || is_native_mobile? || captcha_verified?)
    associate_attachments(@ticket, params)
    build_ticket_attachments
    @ticket.skip_notification = skip_notifications
    
    return false unless @ticket.save_ticket

    if params[:meta]
      params_meta = params_hash(params[:meta])
      note = @ticket.notes.build(
        note_body_attributes: { body: params_meta.map { |k, v| "#{k}: #{v}" }.join("\n") },
        private: true,
        source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['meta'],
        account_id: current_account.id,
        user_id: current_user && current_user.id
      )
      note.save_note
    end

    notify_cc_people cc_emails unless cc_emails.blank?
    @ticket
    
  end
  # rubocop:enable PerceivedComplexity, CyclomaticComplexity

  def handle_screenshot_attachments
    decoded_file = Base64.decode64(params[:screenshot][:data])
    #.png format added as "png" file was sent from front end
    file = Tempfile.new([params[:screenshot][:name], '.png'.freeze]) 
    file.binmode
    file.write decoded_file
    attachment = @ticket.attachments.build(:content => file, :account_id => @ticket.account_id)
    file.close
  end

  def notify_cc_people cc_emails
      Helpdesk::TicketNotifier.send_with_sidekiq(:send_cc_email, @ticket , {cc_emails: cc_emails})
  end
  def set_default_values
    @ticket.status = OPEN unless (Helpdesk::TicketStatus.status_names_by_key(current_account).key?(@ticket.status) or @ticket.ticket_status.try(:deleted?))
    @ticket.source = TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal] if @ticket.source == 0
    @ticket.email ||= current_user && current_user.email
    @ticket.workspace_id ||= Workspace.primary_workspace_display_id
  end
  
  #handle_attachments part ideally should go to the ticket model. And, 'attachments' is a protected attribute, so 
  #we are getting the mass-assignment warning right now..
  def build_ticket_attachments
    handle_screenshot_attachments unless params[:screenshot].blank?
    attachment_builder(@ticket, @attachments, params[:cloud_file_attachments] )
  end
  
  def split_the_ticket
    @source_ticket = current_account.tickets.find_by(display_id: params[:id])
    @note = @source_ticket.notes.find(params[:note_id])
    create_ticket_from_note
    flash[:notice] = I18n.t(:'flash.general.create.success', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))
    update_split_activity
    redirect_to @item
  end
  
  def assign_to_agent
    render :partial => "assign_agent"
  end
  
  def update_multiple_tickets
    render :partial => "update_multiple" 
  end

  def configure_export
    @csv_headers = export_fields 
    render :partial => "configure_export"
  end
  
  def export_csv
    # params[:later] = false

    #Handle export in Resque and send a mail to the current user, if the duration selected is more than DATE_RANGE_CSV (in days)
    # if(csv_date_range_in_days > TicketConstants::DATE_RANGE_CSV)
      # params[:later] = true
      params[:portal_url] = main_portal? ? current_account.host : current_portal.portal_url
      SidekiqWorker.enqueue(Export::TicketsExport, params)
      flash[:info] = t("export_data.ticket_export.info")
      redirect_to helpdesk_tickets_path
    # else
    #   csv_tickets_string = Helpdesk::TicketsExport.perform(params)
    #   send_data csv_tickets_string, 
    #           :type => 'text/csv; header=present; charset=utf-8', 
    #           :disposition => "attachment; filename=tickets.csv"
    # end
  end

  def component
    @item = @ticket = current_account.tickets.find_by(id: params[:id])
    init_business_rules(:edit_form, :agent) if params[:component].eql?("ticket_fields")
    render partial: "helpdesk/tickets/show/#{params[:component]}", locals: { ticket: @ticket, search_query: params[:q] }
  end

  def show_scenarios
    ticket = current_account.tickets.find_by(display_id: params[:id]) if params[:id].present?
    render :partial => "helpdesk/tickets/scenarios", :locals => { :ticket => ticket }
  end
  
  def update_split_activity    
   @item.create_activity(current_user, 'activities.tickets.ticket_split.long',
            {'eval_args' => {'split_ticket_path' => ['split_ticket_path', 
            {'ticket_id' => @source_ticket.display_id, 'subject' => @source_ticket.subject}]}}, 'activities.tickets.ticket_split.short') 
                  
  end
  
  def create_ticket_from_note    
    cc_mails = (@note.cc_emails.present? ? @note.cc_emails : [])
    cc_mails.concat(@note.to_emails) if @note.to_emails.present?
    email_configs = current_account.all_email_configs.pluck(:to_email, :reply_email).flatten
    params[:helpdesk_ticket] = permit_hash({
      subject: @source_ticket.subject,
      email: @note.user.email,
      priority: @source_ticket.priority,
      group_id: @source_ticket.group_id,
      email_config_id: @source_ticket.email_config_id,
      status: @source_ticket.status,
      source: @source_ticket.source,
      ticket_type: @source_ticket.major_incident? ? ::TicketConstants::INCIDENT : @source_ticket.ticket_type,
      account_id: current_account.id,
      workspace_id: @source_ticket.workspace_id,
      cc_email: {
        fwd_emails: [],
        cc_emails: cc_mails.delete_if{ |cc_email| email_configs.include?(parse_email(cc_email)[:email]) }
      },
      ticket_body_attributes: { 
        description_html: @note.body_html
      },
      split_ticket_properties: {
        is_split_ticket: true,
        ticket: {
          id: @source_ticket.display_id,
          name: @source_ticket.subject
        }
      }
    })
    build_tkt_obj
    move_cloud_files
    @item.skip_closure_rules = true
    if @item.save_ticket
      move_attachments
      update_attachment_mapping # Update attachment_mapping after changing the attachable_type to Helpdesk::Ticket.
      destroy_note_and_activity
      add_activity_for_source_ticket @item
      { success: true }
    else
      { success: false }
    end
  end

  def build_tkt_obj
    @item = scoper.is_a?(Class) ? scoper.new(params[:helpdesk_ticket]) : scoper.build(params[:helpdesk_ticket])
  end
  
  def add_activity_for_source_ticket ticket
    @source_ticket.update_attribute(:split_ticket_properties, {
      is_split_ticket: false,
      ticket: {
        id: ticket.display_id,
        name: ticket.subject
      }
    })
  end
  
  def destroy_note_and_activity
    @note.destroy
  end
  
  
  ## Need to test in engineyard--also need to test zendesk import
  def move_attachments   
    @note.attachments.update_all({:attachable_type =>"Helpdesk::Ticket" , :attachable_id => @item.id})
    @note.inline_attachments.update_all({:attachable_type =>"Ticket::Inline" , :attachable_id => @item.id})
  end

  def update_attachment_mapping
    @item.attachments.map(&:create_attachment_mapping)
  end

  def move_cloud_files #added to support cloud_file while spliting tickets
    @note.cloud_files.each do |cloud_file|
      @item.cloud_files.build(:url => cloud_file.url,:filename => cloud_file.filename, 
        :application_id => cloud_file.application_id)
    end
  end
  
  def search_tweets
    @search_keys = (current_account.twitter_handles.first.search_keys) || [] 
    @search_keys
  end  
  
  def reply_twitter_handle query
    current_account.twitter_search_keys.find_by_search_query(query).twitter_handle.id
  end
   
  def decode_utf8_b64(string)
      URI::DEFAULT_PARSER.unescape(CGI::escape(Base64.decode64(string)))
  end

  def reply_to_conv
    render partial: '/helpdesk/tickets/show/reply_form',
           locals: { id: 'send-email', cntid: "cnt-reply-#{@conv_id}", conv_id: @conv_id,
           note: [@ticket, Helpdesk::Note.new(private: true)] }
  end

  def forward_conv
    render :partial => "/helpdesk/tickets/show/forward_form",
           :locals => { :id => "send-fwd-email", :cntid => "cnt-fwd-#{@conv_id}", :conv_id => @conv_id,
           :note => [@ticket, Helpdesk::Note.new(:private => true)] }
  end
  
  def add_requester
    @user = current_account.users.new
    @user.user_emails.build({:primary_role => true})
    render :partial => "contacts/add_requester_form"
  end

  def full_paginate
    total_entries = params[:total_entries]
    if(total_entries.blank? || total_entries.to_i == 0)
      load_cached_ticket_filters
      load_ticket_filter
      db_type = (params[:wf_order] && params[:wf_order].to_sym.eql?(:requester_responded_at)) ? :run_on_replica : :run_on_primary
      total_entries = full_paginate_count(db_type)
    end
    @ticket_count = total_entries.to_i
  end

  def decoded_data_hash
    data_hash = params[:data_hash].is_a?(Array) ? params[:data_hash] : ActiveSupport::JSON.decode(params[:data_hash])
    if data_hash && !params[:filter_name].eql?("spam") and !params[:filter_name].eql?("deleted") and !params[:filter_name].eql?("archived_tickets")
      data_hash.push({ "condition" => "spam", "operator" => "is", "value" => false })
      data_hash.push({ "condition" => "deleted", "operator" => "is", "value" => false })
    end
    data_hash
  end

  def get_tag_name
    if params[:tag_id].present?
    params[:tag_name] = Helpdesk::Tag.find(params[:tag_id]).name
    end

  end

  def clear_filter
    if params[:requester_id]
      params[:data_hash] = ActiveSupport::JSON.encode [{"operator"=>"is_in", 
                            "condition"=>"requester_id", "value"=> params[:requester_id] }]

      @ticket_filter.query_hash = [{"operator"=>"is_in", "condition"=>"requester_id", 
                                    "value"=> params[:requester_id] }]
                                    
      cache_filter_params
      @requester_id_param = params[:requester_id]
    elsif params[:tag_name]
      params[:data_hash] = ActiveSupport::JSON.encode [{"operator"=>"is_in",
                                                        "condition"=>"helpdesk_tags.name", "value"=> params[:tag_name] }]

      @ticket_filter.query_hash = [{"operator"=>"is_in",
                                    "condition"=>"helpdesk_tags.name", "value"=> params[:tag_name] }]

      cache_filter_params
    elsif params[:company_id]
      params[:data_hash] = ActiveSupport::JSON.encode [{"operator"=>"is_in", 
                            "condition"=>"users.customer_id", "value"=> params[:company_id] }]
      
      @ticket_filter.query_hash = [{"operator"=>"is_in", "condition"=>"users.customer_id", 
                                    "value"=> params[:company_id] }]
      cache_filter_params
    end
  end

  private

    def validate_export_params
      if TicketConstants::STATES_HASH.exclude?(params[:ticket_state_filter].to_sym)
        flash[:error] = 'Unsupported filter'.freeze
        redirect_to helpdesk_tickets_path and return
      end
    end

    def build_ticket
      @cc_email_list = fetch_valid_emails(params[:cc_emails])
      #Using .dup as otherwise its stored in reference format(&id0001 & *id001).
      ticket_params = get_ticket_params @cc_email_list
      @ticket = current_account.tickets.build(ticket_params)
      @ticket.requester_portal_selection = params[:requester_portal_selection] if params[:requester_portal_selection].present?
      return if @ticket.workspace_id.present?
      @ticket.workspace_id =
        if @is_support_portal && Account.current.multiple_portals_itsm_enabled?
          Helpdesk::TicketField.new_ticket_workspace
        else
          Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        end
    end

    def set_portal_params
      return unless ::Account.current.multiple_portals_itsm_enabled?

      params[:requester_portal_selection] = strict_portal_selection('helpdesk.tickets.views.invalid_portal_requester')
      params[:source_portal_id] = current_portal.id
    end

    def full_paginate_count(db_type)
      Sharding.run_on_replica do
        begin
          false_positive = current_account.ticket_count_from_db? or @ticket_filter.name.eql?("ml_predicted")
          raise @ticket_filter.name if false_positive
          Dashboard::Widgets::SearchServiceTrendCount.new(trends: [{view: params[:filter_name],
              module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:ticket],
              data_hash: (params[:filter_name].blank? || params[:unsaved_view] || params[:data_hash] ) ? decoded_data_hash : nil }]).fetch_count["total"]
        rescue => e
          NewRelic::Agent.notice_error(e) unless false_positive
          options = fetch_full_paginate_options(db_type)
          local_scoper = current_account.tickets.permissible(current_user).joins(options[:joins]).where(options[:conditions])
          local_scoper = local_scoper.distinct if options[:distinct]
          local_scoper.count
        end
      end
    end

    def fetch_full_paginate_options(db_type, options = {})
      Sharding.public_send(db_type) do
          @ticket_filter.deserialize_from_params(params)
          joins = @ticket_filter.get_joins(@ticket_filter.sql_conditions)
          joins[0].concat(@ticket_filter.states_join) if @ticket_filter.sql_conditions[0].include?("helpdesk_ticket_states")
          options = { joins: joins, conditions: @ticket_filter.sql_conditions}
          if @ticket_filter.sql_conditions[0].include?("helpdesk_tags.name")
            options[:distinct] = true
            options[:select] = :id
          end
      end
      options
    end

    def captcha_verified?
      current_account.skip_captcha? || verify_recaptcha(model: @ticket,
                                        message: I18n.t('captcha_verify_message'),
                                        hostname: current_portal.method(:matches_host?),
                                        secret_key: current_account.recaptcha_secret_key)
    end

  def ticket_fields_with_picklists(preload_nested: false, workspace: Account.current)
    return @ticket_fields_with_picklists if defined?(@ticket_fields_with_picklists)
    @ticket_fields_with_picklists = if preload_nested
                                      current_portal.safe_send('ticket_fields_with_nested_fields', [:custom_dropdown, :custom_multi_select_dropdown], workspace)
                                    else
                                      current_portal.safe_send('optimised_ticket_fields_scoper', workspace: workspace)
                                    end
  end
end
