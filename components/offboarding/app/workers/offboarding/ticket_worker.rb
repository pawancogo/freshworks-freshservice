# frozen_string_literal: true
module Offboarding
  class TicketWorker < BaseWorker
    include SupportOffboardingControllerMethods
    include Constants
    include LiquidTemplateSafeRenderer
    include OffboardingTicketHelper
    include OffboardingTickets::OffboardingVisibleFieldsHelper
    include OffboardingLookupHelper

    sidekiq_options queue: :relatedtickets

    def perform(args)
      begin
        @ticket_mapping_entry = {}
        @account = Account.current
        set_current_user(args)
        @offboarding_form = @account.employee_offboarding_form
        return unless @offboarding_form.active
        @groups = @account.groups_from_cache.pluck(:id, :name).to_h
        return unless valid_offboarding_request?(args[:offboarding_req_id])
        preload_lookup_fields([@offboarding_request])
        process_cmdb_attributes
        process_checklists
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error while validating and creating the tickets for the offboarding request : #{@offboarding_request.id} \n Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    private

    def process_cmdb_attributes
      return unless @account.features_included?(FeatureConstants::CMDB)
      @user = get_offboarding_user
      return if @user.blank?
      process_asset_attributes
      process_software_attributes
    end

    def process_asset_attributes
      @asset_form = @account.offboarding_asset_form
      return unless @offboarding_form.form_data[:asset_ticket_creation]
      @asset_form_fields = @asset_form.form_data[:fields].keys
      @user_assets = @user.config_items.index_by(&:id)
    end

    def process_software_attributes
      @user_softwares = {}
      @software_form = @account.offboarding_software_form
      return unless @offboarding_form.form_data[:software_ticket_creation]
      @software_form_fields = @software_form.form_data[:fields].keys
      actor_id = @offboarding_request.actor_data.where.not(software_data: [nil, {}]).last&.actor_id
      sw_statuses = @software_form.software_status_enabled(actor_id) ? @software_form.software_statuses(actor_id) : DEFAULT_SOFTWARE_STATUS
      Rails.logger.info "sw_statuses = #{sw_statuses}"
      if sw_statuses.present?
        @user_softwares[:filter_by_status_code] = @user.applications.where(status_id: sw_statuses).index_by(&:id)
        @user_softwares[:all_other_softwares] = @user.applications.where.not(status_id: sw_statuses).index_by(&:id)
      else
        @user_softwares[:all_other_softwares] = @user.applications.index_by(&:id)
      end
    end

    def get_offboarding_user
      user_id = @offboarding_request.offboarding_user_id
      @account.all_users.find(user_id) if user_id.present?
    end

    # Ticket Visible Fields Processing begins --
    def process_checklists
      begin
        form_field_data = {}
        @assets_form_data, @software_form_data, @other_software_form_data, @predecessor_ticket_ids = {}, {}, {}, []
        @mapped_assets_form_data = {} # To store visible asset form data excluding common fields for creating asset tickets
        @mapped_sw_form_data = {} # To store visible sw form data excluding common fields for creating sw tickets
        @offboarding_request.actor_data.each do |offboarding_data| # construct actor fields and items information
          form_field_data[offboarding_data.actor_id] = get_flattend_fields(offboarding_data.field_data).index_by { |field| field['id'] } #  initiator field data
          @assets_form_data.merge! get_form_data(@user_assets.present?, offboarding_data.asset_data) if @offboarding_request.asset_enabled? # asset data
          @software_form_data.merge! get_form_data(@user_softwares.present?, offboarding_data.software_data) if @offboarding_request.software_enabled? # sw data
        end
        validate_user_asset_data
        validate_user_software_data
        create_offboarding_tickets(form_field_data)
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error while validating and creating the tickets for the offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      ensure
        @eof_parent_ticket.enqueue_special_workflow_job
        Current.parent_tkt_id = nil
        @account.tickets.where(id: @predecessor_ticket_ids.uniq).map(&:enqueue_special_workflow_job)
      end
    end

    # Asset fields processing begins
    def validate_user_asset_data
      # return if @offboarding_request.asset_enabled? && @assets_form_data.blank?
      @asset_visible_data = {}
      offboarding_templates = @account.offboarding_templates
      # Iterating all templates to populate visible asset and sw fields in tickets
      offboarding_templates.each do |template|
        process_asset_data(managed_by_groups?(template), template)
      end
    end

    def process_asset_data(managed_by_groups, template)
      formatted_asset_data, @asset_visible_data[template.id] = {}, {}
      @asset_visible_data[template.id]['assets_form_data'] ||= []
      @user&.config_items&.group_by(&:group_id).each do |group_id, assets|
        assets.each { |asset| handle_asset(asset, managed_by_groups, group_id, template, formatted_asset_data) }
      end
      update_asset_data(template, formatted_asset_data) if mapped_asset_sw_data?(template, 'asset')
    end

    def handle_asset(asset, managed_by_groups, group_id, template, formatted_asset_data)
      asset_id = asset.id.to_s
      return if @offboarding_request.asset_enabled? && !@assets_form_data.key?(asset_id)
      return unless mapped_asset_sw_data?(template, 'asset')
      asset_hash_based_on_config(asset, managed_by_groups, group_id, template, formatted_asset_data)
    end

    def asset_hash_based_on_config(asset, managed_by_groups, group_id, template, formatted_asset_data)
      default_group_id = get_default_group_id(template, asset, managed_by_groups, group_id)
      key = (default_group_id || '0').to_s
      form_data = @offboarding_request.asset_enabled? ? build_asset_field_data(asset, template.template_data['asset_data'], template.asset_template?) : []
      formatted_asset_data[key] ||= []
      formatted_asset_data[key] << { "#{asset.id}": { asset_name: asset.name, form_data: form_data, workspace_id: asset.workspace_id } } if template.asset_template?
      @asset_visible_data[template.id]['assets_form_data'] << { "#{asset.id}": { asset_name: asset.name, form_data: form_data, workspace_id: asset.workspace_id } } if form_data.present?
    end

    def update_asset_data(template, formatted_asset_data)
      @mapped_assets_form_data[template.id] = formatted_asset_data
      asset_cmn_visible_data = build_asset_field_data(template.template_data['asset_data'], false)
      @asset_visible_data[template.id]['common_fields'] = asset_cmn_visible_data.presence || [] if @offboarding_form.eof_ticket_flag(:asset_ticket_creation)
    end

    def get_default_group_id(template, asset, managed_by_groups, group_id)
      default_group_id = @account.more_than_one_workspace? ? template.template_data.dig(:custom_data, :assign_groups, asset.workspace_id.to_s) : template.template_data.dig(:custom_data, :group_id)
      managed_by_groups ? (group_id.presence || default_group_id) : default_group_id
    end

    # Sw fields processing begins
    def validate_user_software_data
      # return if @offboarding_request.software_enabled? && @software_form_data.blank?

      @sw_visible_data = {}
      offboarding_templates = @account.offboarding_templates
      offboarding_templates.each do |template|
        handle_sw_status(template)
      end
      process_sw_form_data
    end

    def process_sw_data(template = nil)
      formatted_sw_data, @sw_visible_data[template.id] = {}, {}
      valid_softwares = fetch_valid_softwares
      @software_form_data.keys.map(&:to_s).each do |sw_id|
        software = @user_softwares&.dig(:filter_by_status_code, sw_id.to_i)
        handle_software(sw_id, software, template, formatted_sw_data) if valid_softwares.include?(sw_id.to_i)
      end
      update_sw_data(template, formatted_sw_data) if mapped_asset_sw_data?(template, 'software')
    end

    def handle_software(sw_id, software, template, formatted_sw_data)
      return unless mapped_asset_sw_data?(template, 'software')

      sw_hash_based_on_config(sw_id, software, template, formatted_sw_data)
    end

    def sw_hash_based_on_config(sw_id, software, template, formatted_sw_data)
      form_data = @offboarding_request.software_enabled? ? build_sw_field_data(software, template.template_data['software_data'], template.managed_software_template?) : []
      formatted_sw_data[sw_id] = { software_name: software.name, form_data: form_data, workspace_id: software.workspace_id } if template.software_template?
      @sw_visible_data[template.id][software.id] = { software_name: software.name, form_data: form_data, workspace_id: software.workspace_id } if form_data.present?
    end

    def update_sw_data(template, formatted_sw_data)
      sanitized_common_sw_data = @offboarding_request.software_enabled? ? build_sw_field_data(template.template_data['software_data'], false) : []
      @sw_visible_data[template.id]['common_fields'] = sanitized_common_sw_data.presence || [] if @offboarding_form.eof_ticket_flag(:software_ticket_creation)
      @mapped_sw_form_data[template.id] = formatted_sw_data if formatted_sw_data.present?
    end

    def process_sw_disabled(template)
      formatted_sw_data = {}
      return if @user_softwares&.[](:filter_by_status_code).blank?
      @user_softwares[:filter_by_status_code].map do |id, software|
        form_data = @software_form_data.present? ? @software_form_data[id] : []
        formatted_sw_data[id] = { software_name: software.name, form_data: form_data, workspace_id: software.workspace_id }
      end
      @mapped_sw_form_data[template.id] = formatted_sw_data # if formatted_sw_data.present?
    end

    def process_sw_form_data
      formatted_sw_data = {}
      return if @user_softwares&.[](:all_other_softwares).blank?
      @user_softwares[:all_other_softwares].map do |sw_id, software|
        formatted_sw_data["#{sw_id}"] = { software_name: software.name, workspace_id: software.workspace_id }
      end
      @other_software_form_data = formatted_sw_data
    end

    def create_offboarding_tickets(form_field_data)
      @ticket_template_mapping = {}
      create_parent_ticket(form_field_data)
      create_pred_succ_tickets(@ticket_heirarchy, form_field_data)
    end

    def create_parent_ticket(form_field_data)
      parent_template = @account.offboarding_templates.find_by(parent_template_id: 1)
      create_ticket(parent_template, form_field_data)
      @checklist_details.delete(parent_template.id.to_s)
      @ticket_heirarchy.delete(parent_template.parent_template_id.to_s)
    end

    # Ticket is created in order in order to get the mapping and to satisfy the service item conditions
    def create_pred_succ_tickets(ticket_heirarchy, form_field_data)
      ticket_heirarchy.map do |pred_tkt_id, succ_ticket_ids|
        predecessor_ticket_id = @ticket_template_mapping.dig(pred_tkt_id.to_s).presence
        unless predecessor_ticket_id
          Current.has_successor_tickets = succ_ticket_ids.present?
          predecessor_ticket_id = create_associated_tickets(pred_tkt_id, form_field_data)
          @predecessor_ticket_ids << predecessor_ticket_id if Current.has_successor_tickets
          Current.has_successor_tickets = false
        end
        succ_ticket_ids.each do |checklist_detail_id|
          if checklist_detail_id.is_a?(Hash)
            create_pred_succ_tickets(checklist_detail_id, form_field_data)
            checklist_detail_id = checklist_detail_id.keys.first
          end
          create_associated_tickets(checklist_detail_id.to_s, form_field_data, predecessor_ticket_id)
        end if predecessor_ticket_id.present?
      end
    end

    def create_ticket(check_list_entry, form_field_data)
      return unless validate_checklist?(check_list_entry)
      ticket = build_offboarding_ticket(check_list_entry)
      if @parent_ticket_id.nil? && check_list_entry.is_parent_template?
        ActiveRecord::Base.transaction do
          ticket.save_ticket!
          @eof_parent_ticket = ticket
          Current.parent_tkt_id = ticket.id
          @parent_ticket_id = ticket.id
          @offboarding_request.ticket_id = @parent_ticket_id
          @offboarding_request.status = FormService::EmpOnboardingConstants::STATUS[:in_progress]
          @offboarding_request.save!
        end
      else
        ticket.build_major_tickets_association(major_ticket_id: @parent_ticket_id)
        ticket.save_ticket!
      end
      save_offboarding_form_field ticket, check_list_entry, form_field_data
    end

    def create_associated_tickets(checklist_detail_id, form_field_data, predecessor_ticket_id = nil)
      check_list_entry = @checklist_details[checklist_detail_id]
      if check_list_entry.present? && validate_checklist?(check_list_entry)
        build_ticket_from_template(check_list_entry, predecessor_ticket_id, form_field_data)
        @checklist_details.delete(checklist_detail_id)
      end
      ticket_id = @ticket_template_mapping[checklist_detail_id]
      @ticket_mapping_entry[checklist_detail_id] = predecessor_ticket_id if predecessor_ticket_id.present? && ticket_id.present? && !@ticket_mapping_entry[checklist_detail_id]&.eql?(predecessor_ticket_id) && save_parent_child_mapping(predecessor_ticket_id, ticket_id, @account.id)
      ticket_id
    end

    def build_ticket_from_template(check_list_entry, pred_tkt_id, form_field_data)
      case check_list_entry.template_data.dig(:custom_data, :type)&.to_sym
      when :asset
        create_asset_tickets(check_list_entry, pred_tkt_id, form_field_data)
      when :software
        create_software_tickets(check_list_entry, pred_tkt_id, form_field_data,
                                @user_softwares&.dig(:filter_by_status_code), true, @mapped_sw_form_data[check_list_entry.id])
      when :other_softwares
        create_software_tickets(check_list_entry, pred_tkt_id, form_field_data,
                                @user_softwares&.dig(:all_other_softwares), false, @other_software_form_data)
      else
        save_assoc_ticket(check_list_entry, pred_tkt_id, form_field_data)
      end
    end

    def save_assoc_ticket(check_list_entry, predecessor_ticket_id, form_field_data, options = {})
      begin
        template_mapping_id = check_list_entry.id.to_s
        ticket = build_offboarding_ticket(check_list_entry, options)
        ticket.build_major_tickets_association(major_ticket_id: @parent_ticket_id)
        ticket.save_ticket!
        @ticket_template_mapping[template_mapping_id] = ticket.id
        save_offboarding_form_field ticket, check_list_entry, form_field_data, options[:sw_id]
        ticket_id = @ticket_template_mapping[template_mapping_id]
        @ticket_mapping_entry[template_mapping_id] = predecessor_ticket_id if predecessor_ticket_id.present? && ticket_id.present? && save_parent_child_mapping(predecessor_ticket_id, ticket_id, @account.id)
        ticket
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error while creating child tickets for the offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    def create_asset_tickets(check_list_entry, pred_tkt_id, form_field_data)
      begin
        return if @user_assets.blank?
        process_mapped_asset_data(check_list_entry, pred_tkt_id, form_field_data)
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error while creating asset related tickets for the offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    def associate_assets(ticket, assets)
      asset_params = {'cmdb_requests_attributes' => {'item_ids' => assets} }
      ticket.update(asset_params)
      ticket
    end

    def create_software_tickets(check_list_entry, pred_tkt_id, form_field_data, sw_filtered_list, multiple_tickets, sw_form_data)
      begin
        return if sw_filtered_list.blank? || sw_form_data.blank?
        if multiple_tickets
          process_mapped_sw_data(sw_form_data, sw_filtered_list, check_list_entry, pred_tkt_id, form_field_data)
        else
          @sw_visible_data[check_list_entry.id.to_i] ||= {}
          @sw_visible_data[check_list_entry.id.to_i].merge!(@other_software_form_data)
          save_assoc_ticket(check_list_entry, pred_tkt_id, form_field_data)
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        Rails.logger.error("Error while creating software related tickets for the offboarding request : Exception: #{e.class} \n Exception Message: #{e.message} \n backtrace: #{e.backtrace}")
      end
    end

    def build_offboarding_ticket(check_list_entry, options = {})
      tkt_group_id = check_list_entry.group_id
      tkt_group_id, group_name = asset_group_name(tkt_group_id, options[:group_id]) if check_list_entry.asset_template?
      ticket = ticket_obj(tkt_group_id, group_name, check_list_entry, options)
      ticket.workspace_id = checklist_item_ws_id(check_list_entry, options) || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      ticket
    end

    def ticket_obj(tkt_group_id, group_name, check_list_entry, options)
      @account.service_requests.new(subject: CGI.unescapeHTML(replace_placeholders(check_list_entry.template_data[:custom_data][:subject], check_list_entry, group_name || options[:software_name]).truncate(CommonConstants::MAX_TICKET_SUBJECT_LEN)),
                                    email: @offboarding_request.requester.try(:email),
                                    cc_email: Helpdesk::Ticket.default_cc_hash,
                                    status: (check_list_entry.template_data.dig(:status)&.to_i || ::Ticket::TicketField::TicketStatus::OPEN),
                                    source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:offboarding],
                                    priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
                                    group_id: tkt_group_id)
    end

    def save_offboarding_form_field (ticket, check_list_entry, form_field_data, sw_id = nil)
      fd_hash = build_field_data_hash check_list_entry, form_field_data
      sw_data = get_other_software_data(check_list_entry, sw_id) if sw_id.present?
      sw_data = sw_data ? sw_data : fetch_visible_data(check_list_entry, @sw_visible_data, check_list_entry.software_template?)
      onboarding_form_field_entry = ticket.build_offboarding_data(field_data: fd_hash)
      onboarding_form_field_entry.write_offboarding_tkt_form_field(:asset_data, get_asset_data(check_list_entry, ticket.group_id))
      onboarding_form_field_entry.write_offboarding_tkt_form_field(:software_data, sw_data)
      onboarding_form_field_entry.save!
    end

    def valid_offboarding_request?(off_req_id)
      @offboarding_request = @account.offboarding_requests.find_by(id: off_req_id)
      return false if @offboarding_request.nil? || @offboarding_request.ticket_id
      @ticket_heirarchy, @checklist_details = get_parent_and_associated_tickets
      predecessor_successor_tickets(@ticket_heirarchy)
      true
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
      @account.offboarding_templates.each do |template|
        template_list["#{template.id}"] = template
        template_heirarchy["#{template.id}"] = [] if template_heirarchy["#{template.id}"].blank? && template.parent_template_id != 1
        template_heirarchy["#{template.parent_template_id}"] = (template_heirarchy.dig("#{template.parent_template_id}").present? ? template_heirarchy["#{template.parent_template_id}"].append(template.id) : [template.id]) if template.parent_template_id.present? && ![1, 0].include?(template.parent_template_id)
      end
      return template_heirarchy, template_list
    end

    def save_parent_child_mapping(predecessor_ticket_id, successor_ticket_id, account_id)
      return if (predecessor_ticket_id.nil? || successor_ticket_id.nil?) && !predecessor_ticket_id.eql?(successor_ticket_id)
      TicketMappings.create(predecessor_ticket_id: predecessor_ticket_id, successor_ticket_id: successor_ticket_id, account_id: account_id)
    end
  end
end
