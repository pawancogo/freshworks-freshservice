# frozen_string_literal: true

module Archival
  module LegoUtil

  include ArchivalConstants

  def delete_lego_entity(lego_entity_id)
    newrelic_begin_rescue do
      Lego::ArchivedEntity.delete(lego_entity_id)
    end
    false
  end

  def bulk_fetch_archived_tickets_from_lego(record_ids)
    newrelic_begin_rescue do
      lego_entity_id = Account.current.ticket_archival_lego_entityid_from_cache
      Lego::ArchivedRecord.where(lego_entity_id.to_i, { id: record_ids })
    end
  end

  def add_lego_record(base_obj, association_data)
    entity_name = base_obj.class.name.demodulize.downcase
    lego_entity_id = Account.current.safe_send("#{entity_name}_archival_lego_entityid_from_cache")
    lego_entity_id = send("populate_#{entity_name}_archival_lego_form") if lego_entity_id.blank?
    newrelic_begin_rescue do
      #store default fields data
      archival_class_name = base_obj.class.name.to_sym
      record_params = ::Archival::ArchivalConstants::DEFAULT_MODEL_FIELDS[archival_class_name].each_with_object({}) do |default_field, record_params|
        record_params[default_field] = base_obj.safe_send(default_field.to_s) rescue nil
      end

      ::Archival::ArchivalConstants::FILTER_SUPPORTED_FIELDS[archival_class_name].each do |filter_field|
        record_params[filter_field] = filter_field.eql?(:tag_ids) ? base_obj.safe_send(filter_field.to_s).map(&:to_s) : base_obj.safe_send(filter_field.to_s) rescue nil
      end

      meta_json = Hash.new
      #store meta fields data
      ::Archival::ArchivalConstants::DEFAULT_META_FIELDS[archival_class_name].each do |default_field|
        meta_json[default_field] = base_obj.safe_send(default_field.to_s) rescue nil
      end
      record_params["#{entity_name}_meta_data".to_sym] = meta_json.to_json
      #convert date_time fields to desired format
      ::Archive::Core::Ticket::FORMAT_DATE_TIME_FIELDS.each do |key, convertor|
        conversion_hash = association_data.key?(key) ? association_data[key.to_sym] : record_params
        convertor.call(conversion_hash)
      end
      # store association_data
      record_params[:association_data] = association_data.to_json
      lego_record = Lego::ArchivedRecord.new({ entity_id: lego_entity_id.to_i, data: record_params, params: {include: 'clob-fields'} })
      is_saved = lego_record.save
      return lego_record if is_saved

      # Get the error message if present
      if lego_record.errors.present?
        error_msg = lego_record.errors.messages&.dig(:entity_record)&.first&.dig(:errors)&.first&.dig(:message).downcase
      else
        error_msg = ""
      end

      if error_msg.include?('record with the given value exists')
        lego_records = Lego::ArchivedRecord.where(lego_entity_id.to_i, {id: [base_obj.id]})
        lego_record = lego_records.data.first
        lego_record = Lego::ArchivedRecord.find(lego_record.id, lego_entity_id.to_i, {include: 'clob-fields'})
        return lego_record if lego_record.present?

      elsif error_msg.include?('exhausted') || error_msg == ""
        Rails.logger.info("Sleeping for #{ArchivalConstants.sleep_duration}! ticket_id: #{base_obj.id}, account_id: #{Account.current.id}")
        sleep(ArchivalConstants.sleep_duration)
        return lego_record if lego_record.save
      end

      Rails.logger.error "exception in archiving ticket- lego_record: parent_id #{base_obj.id}, account_id: #{Account.current.id}, lego_entity_id: #{lego_entity_id}, error_messages: #{lego_record.errors.messages}"
      return lego_record
    end
    false
  end

  def populate_ticket_archival_lego_form
    account = Account.current
    entity_params = {
      title: "ticket_archival_form",
      description: "Stores archived ticket data",
      fields: ticket_fields_data
    }
    begin
      entity_params[:prefix] = ARCHIVAL_BO_DISPLAY_ID
      entity_params[:name] = entity_params[:title]
      entity_params[:organisation_id] = fetch_org_id(account)
      entity_params[:tenant] = account.id
      entity_params[:product_name] = LEGO_ARCHIVAL_CONFIG['product_name']
      archive_lego_entity = Lego::ArchivedEntity.new(entity_params)
      form_saved = archive_lego_entity.save
      if form_saved
        ticket_archival_form = account.service_forms.find_by(module_id: FormService::Constants::FORM_MODULES[:ticket_archival])
        now = Time.now.utc
        if ticket_archival_form
          ticket_archival_form.update_columns(
            name: 'Ticket Archival Form'.freeze,
            service_form_id: archive_lego_entity.id,
            version: 1,
            created_at: now,
            updated_at: now
          )
        else
          ServiceForm.insert({
            account_id: account.id,
            name: 'Ticket Archival Form'.freeze,
            module_id: FormService::Constants::FORM_MODULES[:ticket_archival],
            service_form_id: archive_lego_entity.id,
            version: 1,
            created_at: now,
            updated_at: now
          })
        end
        account.clear_ticket_archival_lego_entityid_from_cache
        archive_lego_entity.id
      end
    rescue => e
      Rails.logger.error "Error occurred while creating ticket_archival_form for account id: #{account.id}"
      NewRelic::Agent.notice_error(e, custom_params: { description: "Error occurred while creating ticket_archival_form for account id: #{account.id}" })
    end
  end

  private

  def ticket_fields_data
    [
      { name: "id", label: "Ticket id", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true, field_options: {"lego_unique_field": "true"} },

      { name: "requester_id", label: "Requester", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true },

      { name: "requested_for", label: "Requested_for", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false },

      { name: "subject", label: "Subject", type: :text,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false },

      { name: "ticket_type", label: "Type", type: :text,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true
      },

      { :name => "source", :label => "Source", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false },

      { :name => "status", :label => "Status", :description => "Ticket status", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true },

      { :name => "urgency", :label => "Urgency", :description => "Ticket urgency", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true },

      { :name => "impact", :label => "Impact", :description => "Ticket impact", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true },

      { :name => "priority", :label => "Priority", :description => "Ticket priority", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true },

      { name: "group_id", label: "Group", description: "Ticket group", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false},

      { name: "responder_id", label: "Assigned to", description: "Agent", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false },

      { name: "department_id_value", label: "Department", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false  },

      { :name => "tag_ids", :label => "ticket tags ids", :description => "ticket tags ids", type: :multi_select_lookup,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false, link: "DUMMY" }, # TODO: lego expecting link not to be nil/empty

      { :name => "category", :label => "Category", :description => "Ticket category", type: :text,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false},

      { :name => "sub_category", :label => "Sub-Category", :description => "Ticket Sub Category", type: :text,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false},

      { :name => "item_category", :label => "Item", :description => "Ticket Item", type: :text,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: false},

      { :name => "workspace_id", :label => "Workspace", :description => "Workspace Id", type: :number,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true},

      { :name => "due_by", :label => "due by", :description => "due by time", type: :date_time,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true},

      { :name => "frDueBy", :label => "fr due by", :description => "fr due by time", type: :date_time,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true},

      # ::TicketArchival::ArchivalConstants::DEFAULT_META_FIELDS
      { :name => "ticket_meta_data", :label => "ticket meta data", :description => "ticket meta data", type: :paragraph,
        filterable: false, visible: true, editable: true, searchable: false, deleted: false, required: true},

      # need to change once lego api contract finalized
      { "name": "association_data", "label": "association data", "type": "CLOB", "required": false, "editable": false,
        "visible": true, "deleted": false, "filterable": false, "searchable": false },

      { :name => "created_at", :label => "ticket created time", :description => "ticket created time", type: :date_time,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true},

      { :name => "updated_at", :label => "ticket updated time", :description => "ticket updated time", type: :date_time,
        filterable: true, visible: true, editable: true, searchable: false, deleted: false, required: true}
    ]
  end

  def fetch_org_id(account)
    # lego requirement: send org_id only for org v2. send 0 for fresh id disabled and v1
    return account.organisation&.org_uid if account.freshid_org_v2_enabled?
    Itil::BusinessObject::BoConstants::DEFAULT_FRESH_ID
  end

  end
end
