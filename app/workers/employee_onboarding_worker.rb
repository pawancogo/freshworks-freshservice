class EmployeeOnboardingWorker < BaseWorker
  include SupportOnboardingControllerMethods
  include LiquidTemplateSafeRenderer
  include OnboardingLookupHelper

  sidekiq_options queue: :relatedtickets, retry: 3

  attr_accessor :existing_ticket_template_ids, :template_id_vs_ticket_obj

  def perform(args)
    begin
      @account = Account.current
      return unless valid_onboarding_request?(args[:onboarding_req_id])
      preload_lookup_fields([@onboarding_request])
      sc_enabled = @account.service_catalog_enabled?
      @catalog_items = sc_enabled ? @account.catalog_items.active.visible.index_by(&:id) : {}
      onboarding_form = @account.employee_onboarding_form
      @sf_fields = onboarding_form.form_data[:fields].keys if onboarding_form.present?
      @all_kit_item_ids = @account.onboarding_kits.each_with_object([]) { |kit, obj| kit.item_data.collect { |elem| obj << elem['id'] } }
      process_checklists
   rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error while validating and creating the tickets for the onboarding request : #{@onboarding_request.id} Exception: #{e.class} Exception Message: #{e.message}")
      raise e
    end
  end

  private

  def process_checklists
    form_field_data = {}
    @onboarding_items, @predecessor_ticket_ids = {}, []
    @onboarding_request.actor_data.each do |onboarding_data| # construct actor fields and items information
      form_field_data[onboarding_data.actor_id] = get_flattend_fields(onboarding_data.field_data).index_by { |field| field['id'] }
      if @onboarding_items.key?('additional_data') && onboarding_data.item_data['additional_data'].present?
        @onboarding_items['additional_data'].merge!(onboarding_data.item_data.delete('additional_data')) # to avoid overriding
      end
      @onboarding_items.merge! onboarding_data.item_data
    end
    create_onboarding_tickets(form_field_data)
  rescue => e
    Rails.logger.error("Exception class: #{e.class}")
    Rails.logger.error("Exception message: #{e.message} Backtrace: #{e.backtrace.join("\n")}")
  ensure
    @eob_parent_ticket.enqueue_special_workflow_job
    Current.parent_tkt_id = nil
    @account.tickets.where(id: @predecessor_ticket_ids.uniq).map(&:enqueue_special_workflow_job)
  end

  def create_onboarding_tickets(form_field_data)
    @ticket_template_mapping = {}
    create_parent_ticket(form_field_data)
    create_pred_succ_tickets(@ticket_heirarchy, form_field_data)
  end

  def create_parent_ticket(form_field_data)
    parent_template = @account.onboarding_templates.find_by(parent_template_id: 1)
    if @onboarding_request.ticket_id.blank?
      create_ticket(parent_template, form_field_data)
    else
      ticket = @template_id_vs_ticket_obj[parent_template.id]
      @eob_parent_ticket = ticket
      Current.parent_tkt_id = ticket.id
      @parent_ticket_id = ticket.id
    end
    @checklist_details.delete(parent_template.id.to_s)
    @ticket_heirarchy.delete(parent_template.parent_template_id.to_s)
  end

  def create_ticket(check_list_entry, form_field_data)
    if validate_checklist?(check_list_entry)
      ticket = build_onboarding_ticket(check_list_entry)
      associate_items ticket, check_list_entry
      if @parent_ticket_id.nil? && check_list_entry.is_parent_template? 
        ActiveRecord::Base.transaction do
          ticket.save_ticket!
          @eob_parent_ticket = ticket
          Current.parent_tkt_id = ticket.id
          @parent_ticket_id = ticket.id
          @onboarding_request.ticket_id = @parent_ticket_id
          @onboarding_request.status = FormService::EmpOnboardingConstants::STATUS[:in_progress]
          @onboarding_request.save!
        end
      else 
        ticket.build_major_tickets_association(:major_ticket_id => @parent_ticket_id)
        ticket.save_ticket!
      end
      save_onboarding_form_field ticket, check_list_entry, form_field_data
    end
  end

  # Ticket is created in order in order to get the mapping and to satisfy the service item conditions
  def create_pred_succ_tickets(ticket_heirarchy, form_field_data)
    ticket_heirarchy.map do |pred_ticket_id, succ_ticket_ids|
      predecessor_ticket_id = @ticket_template_mapping.dig(pred_ticket_id.to_s).presence
      unless predecessor_ticket_id
        Current.has_successor_tickets = succ_ticket_ids.present?
        predecessor_ticket_id = create_associated_tickets(pred_ticket_id, form_field_data)
        @predecessor_ticket_ids << predecessor_ticket_id if Current.has_successor_tickets
        Current.has_successor_tickets = false
      end
      succ_ticket_ids.each do |checklist_detail_id|
        if checklist_detail_id.is_a?(Hash)
          create_pred_succ_tickets(checklist_detail_id, form_field_data)
          checklist_detail_id = checklist_detail_id.keys.first
        end
        create_associated_tickets(checklist_detail_id.to_s, form_field_data, predecessor_ticket_id)
      end
    end
  end

  def create_associated_tickets(checklist_detail_id, form_field_data, predecessor_ticket_id = nil)
    check_list_entry = @checklist_details[checklist_detail_id]
    if check_list_entry.present?
      if @existing_ticket_template_ids[check_list_entry.id].present?
        ticket = @template_id_vs_ticket_obj[check_list_entry.id]
        @ticket_template_mapping[checklist_detail_id.to_s] = ticket.id
        @checklist_details.delete(checklist_detail_id)
      elsif validate_checklist?(check_list_entry)
        ticket = build_onboarding_ticket(check_list_entry)
        associate_items ticket, check_list_entry
        ticket.build_major_tickets_association(major_ticket_id: @parent_ticket_id)
        ticket.save_ticket!
        @ticket_template_mapping[checklist_detail_id.to_s] = ticket.id
        save_onboarding_form_field ticket, check_list_entry, form_field_data
        @checklist_details.delete(checklist_detail_id)
      end
    end
    ticket_id = @ticket_template_mapping[checklist_detail_id.to_s]
    save_parent_child_mapping(predecessor_ticket_id, ticket_id, @account.id) if predecessor_ticket_id.present? && ticket_id.present?
    ticket_id
  end

  def validate_checklist? (check_list_entry)

    onb_data_item_ids = []
    @onboarding_items.keys.each { |x| onb_data_item_ids << x.to_s.to_i unless x.to_s.eql?('additional_data') }

    if check_list_entry.get_field_data.present?
      valid_fields_in_form = check_list_entry.get_field_data & @sf_fields
      check_list_entry.template_data[:custom_data][:fields] = valid_fields_in_form
    end

    if check_list_entry.get_item_data.present?
      valid_catalog_in_sys = check_list_entry.get_item_data & @catalog_items.keys & @all_kit_item_ids
      if valid_catalog_in_sys.size > 0 and (valid_catalog_in_sys & onb_data_item_ids).size == 0
        if check_list_entry.is_parent_template?
          check_list_entry.template_data[:custom_data][:items]= []
        else
          return false
        end
      else
        check_list_entry.template_data[:custom_data][:items] = (valid_catalog_in_sys & onb_data_item_ids)
      end
    end
    true
  end

  def build_onboarding_ticket(check_list_entry)
    subject = check_list_entry.template_data[:custom_data][:subject]
    ticket_status = check_list_entry.template_data.dig('status')&.to_i
    ticket = @account.service_requests.new(subject: CGI.unescapeHTML(replace_placeholders(subject).truncate(CommonConstants::MAX_TICKET_SUBJECT_LEN)),
                         email: @onboarding_request.requester.try(:email),
                         cc_email: Helpdesk::Ticket.default_cc_hash,
                         status: (ticket_status || ::Ticket::TicketField::TicketStatus::OPEN),
                         source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:onboarding],
                         priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                         group_id: check_list_entry.group_id)
    ticket.workspace_id = check_list_entry.template_data.dig(:custom_data, :workspace_id) || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    ticket
  end

  def save_onboarding_form_field (ticket, check_list_entry, form_field_data)
    fd_hash = build_field_data_hash check_list_entry, form_field_data

    onboarding_form_field_entry = ticket.build_onboarding_data(field_data: fd_hash, template_id: check_list_entry.id, onboarding_request_id: @onboarding_request.id)
    onboarding_form_field_entry.save!
  end

  def build_field_data_hash (check_list_entry, form_field_data)
    # Process looks complicated as the actor id is saved in a different column in onboarding_data table
    # and is concatenated to the field id in form_templates. This can be re-checked.
    field_hash, needed_info = [],{}
    check_list_entry.template_data[:field_data].each do |field|
      val = field.split('.')
      (needed_info[val[0].to_i] ||= []) << val[1]
    end

    needed_info.keys.each do |actor|
      actor_data = form_field_data[actor]
      if actor_data.present?
        needed_info[actor].each do |actor_field|
          if actor_data[actor_field]
            field_hash << actor_data[actor_field].symbolize_keys
          end
        end
      end
    end
    field_hash
  end

  def associate_items (ticket, check_list_entry)
    check_list_entry.get_item_data.each do |item_id|
      catalog_item = @catalog_items[item_id]
      onboarding_item = @onboarding_items[item_id.to_s]
      onboarding_additional_data = @onboarding_items.dig('additional_data', item_id.to_s)
      if catalog_item && onboarding_item
        req_item = ticket.requested_catalog_items.build(selected: true,item: catalog_item)
        req_item.quantity = onboarding_additional_data.present? ? onboarding_additional_data.dig('quantity') : req_item.quantity
        req_item_value = req_item.build_requested_item_value
        req_item_value.skip_tz_conv = true
        req_item.requested_item_value_attributes = build_item_hash(onboarding_item)
      end
    end
  end

  def build_item_hash (form_item_data)
    item_hash = {}
    form_item_data.each do |value_data|
      next unless value_data["name"].present?
      item_hash[value_data["name"]] = value_data["value"]
      next if value_data["options_meta"].blank?
      # nested fields and dynamic section first level 
      value_data["options_meta"].each { |nested_level| 
        item_hash[nested_level["name"]] = nested_level["value"] 
        #iteration fields in dynamic section
         nested_level["options_meta"].each { |dependent_level| 
          item_hash[dependent_level["name"]] = dependent_level["value"] } if nested_level["options_meta"].present?
      }
    end
    item_hash
  end

  def replace_placeholders (subject)
    render_placeholders_with_fallback(subject, @onboarding_request.placeholders_hash)
  end
  
  def valid_onboarding_request?(ob_req_id)
    @onboarding_request = @account.employee_onboardings.find_by(id: ob_req_id)
    return false if @onboarding_request.nil? || tickets_already_created?
    @ticket_heirarchy, @checklist_details = get_parent_and_associated_tickets
    predecessor_successor_tickets(@ticket_heirarchy)
    Rails.logger.info "Ticket Mappings #{@ticket_heirarchy.inspect}"
    true
  end

  def tickets_already_created?
    @existing_ticket_template_ids = []
    @template_id_vs_ticket_obj = {}
    return false if @onboarding_request.ticket_id.blank?
    template_id_vs_ticket_id = {}
    OnboardingData.where(account_id: @account.id, onboarding_request_id: @onboarding_request.id, requestable_type: 'Helpdesk::Ticket').each { |data| template_id_vs_ticket_id[data.template_id] = data.requestable_id }
    @existing_ticket_template_ids = template_id_vs_ticket_id.keys.sort
    existing_ticket_ids = template_id_vs_ticket_id.values
    ticket_objs = @account.tickets.where(id: existing_ticket_ids)
    ticket_id_vs_template_id = template_id_vs_ticket_id.invert
    ticket_objs.each do |ticket|
      @template_id_vs_ticket_obj[ticket_id_vs_template_id[ticket.id]] = ticket
    end
    return @account.onboarding_templates.ids.sort == @existing_ticket_template_ids
  end

  # method to get the sequence/order of tickets
  # {"18"=>[], "17"=>[18], "16"=>[17], "12"=>[], "11"=>[12], "10"=>[11], "9"=>[10], "8"=>[], "7"=>[8], "6"=>[7, 13, 14], "13"=>[], "14"=>[], "3"=>[16], "2"=>[6, 9, 15], "15"=>[], "1"=>[], "4"=>[], "5"=>[]}
  # Example: {"3"=>[{"16"=>[{"17"=>[18]}]}], "2"=>[{"6"=>[{"7"=>[8]}, 13, 14]}, {"9"=>[{"10"=>[{"11"=>[12]}]}]}, 15], "1"=>[], "4"=>[], "5"=>[]}
  def predecessor_successor_tickets(ticket_heirarchy)
    ticket_heirarchy.map do |pred_tkts, succ_tkts|
      next if succ_tkts.blank?
      succ_tkts.each do |tkt|
        predecessor_successor_tickets(@ticket_heirarchy.slice(tkt.to_s)) if @ticket_heirarchy[tkt.to_s].is_a?(Array) && @ticket_heirarchy[tkt.to_s].present?
        @ticket_heirarchy[pred_tkts.to_s][succ_tkts.find_index(tkt)] = @ticket_heirarchy.slice(tkt.to_s) if @ticket_heirarchy[tkt.to_s].present?
        @ticket_heirarchy.delete(tkt.to_s)
      end
    end
  end

  def get_parent_and_associated_tickets(template_heirarchy = {}, template_list = {})
    @account.onboarding_templates.each do |template|
      template_list["#{template.id}"] = template
      template_heirarchy["#{template.id}"] = [] if template_heirarchy["#{template.id}"].blank? && template.parent_template_id != 1
      template_heirarchy["#{template.parent_template_id}"] = (template_heirarchy.dig("#{template.parent_template_id}").present? ? template_heirarchy["#{template.parent_template_id}"].append(template.id) : [template.id]) if template.parent_template_id.present? && ![1, 0].include?(template.parent_template_id)
    end
    return template_heirarchy, template_list
  end

  def save_parent_child_mapping(predecessor_ticket_id, successor_ticket_id, account_id)
    return if (predecessor_ticket_id.nil? || successor_ticket_id.nil?) && !predecessor_ticket_id.eql?(successor_ticket_id)
    TicketMappings.find_or_create_by(predecessor_ticket_id: predecessor_ticket_id, successor_ticket_id: successor_ticket_id, account_id: account_id)
  end

end
