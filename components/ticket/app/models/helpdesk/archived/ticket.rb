# frozen_string_literal: true


module Helpdesk
  class Archived::Ticket < Helpdesk::Ticket
    include Search::ElasticSearchIndex
    include ::UtilityConcerns::CentralService
    include Workspace::NonArchivedScope
    include TimeTracking::Actions::TimeEntryActions

    DOWNSTREAM_PAYLOAD_BATCH_SIZE = 100

    concerned_with :associations, :central_v2_methods

    include ::Helpdesk::Archived::Ticket::Associations
    include ::Helpdesk::Archived::Ticket::CentralV2Methods

    # This is added to support archived record destroy without unarchivng it
    reset_callbacks(:commit)
    after_initialize :init_all_associations

    delegate :lego_uuid, to: :ticket_archived_data

    after_destroy :destroy_ticket_dependencies, :update_alerts, :handle_dependencies, :remove_lego_record

    central_publishable central_target: :ticket, blueprint: ::Ticket::TicketBlueprint, skip_model_tracking: true, on: %i[destroy]

    attr_accessor :tkt_id, :tkt_display_id, :load_associations

    def initialize(params = nil)
      params ||= {}
      params[:load_associations] = true if params[:load_associations].nil?
      super(params)
    end

    def init_all_associations
      archived_ticket = self
      if load_associations
        archived_ticket.flexifield = archived_ticket.flexifield_data = Flexifield.new
        archived_ticket.ticket_additional_data = Helpdesk::TicketAdditionalData.new
        archived_ticket.multi_select_values = Helpdesk::TicketMsValue.new
        archived_ticket.non_filterable_data = Helpdesk::TicketTextFieldData.new
        archived_ticket.ticket_body = Helpdesk::TicketBody.new
        archived_ticket.ticket_states = Helpdesk::TicketState.new
        archived_ticket.schema_less_ticket = Helpdesk::SchemaLessTicket.new
        archived_ticket.task_dependency = Itil::ItTaskDependency.new
      end
      archived_ticket.id = tkt_id
      archived_ticket.display_id = tkt_display_id
      if load_associations
        itil_tkt = Itil::Ticket.find_by(ticket_id: tkt_id)
        itil_tkt.ticket_obj = archived_ticket
        archived_ticket.itil_ticket = itil_tkt
      end
      archived_ticket
    end

    def update_archived_es_index
      update_es_index
    end

    def update_archived_dependencies(stagger_payloads: false)
      [:notes, :requested_catalog_items].each do |dependent_model|
        safe_send(dependent_model).find_in_batches(batch_size: DOWNSTREAM_PAYLOAD_BATCH_SIZE) do |batch|
          batch.each do |record|
            next if dependent_model == :notes && record.meta?
            record.generate_event_id
            record.update_es_index
            record.safe_send(:push_to_central_v2)
          end
          sleep(3) and Rails.logger.info("Sleeping within update_archived_dependencies #{id} : acc: #{account_id}") if stagger_payloads and batch.size > DOWNSTREAM_PAYLOAD_BATCH_SIZE / 2
        end
      end
    end

    def dup
      dup_entity = super
      dup_entity.flexifield = flexifield
      dup_entity.ticket_additional_data = ticket_additional_data
      dup_entity.multi_select_values = multi_select_values
      dup_entity.non_filterable_data = non_filterable_data
      dup_entity.ticket_body = ticket_body
      dup_entity.ticket_states = ticket_states
      dup_entity.schema_less_ticket = schema_less_ticket
      dup_entity.itil_ticket = itil_ticket
      dup_entity.task_dependency = task_dependency
      dup_entity
    end

    def access_token_val=(token)
      @access_token_val = token
    end

    def access_token
      return @access_token_val if @access_token_val.present?
      super
    end

    def destroy_ticket_dependencies
      workload_data.delete_all
    end

    def update_alerts
      return if ::Ams.account_config.blank?

      unlink_alerts if unlink_alerts? && destroyed?
    end

    def unlink_alerts?
      Account.current.itom_dis_alert_inc? || source.eql?(TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
    end

    def remove_lego_record
      lego_entity_id = Account.current.ticket_archival_lego_entityid_from_cache
      lego_record = Lego::ArchivedRecord.find(lego_uuid, lego_entity_id.to_i)
      lego_record.delete
    end

    def handle_dependencies
      # handling archived_ticket_destroy
      generate_event_id unless event_uuid
      destroy_archived_entities
      delete_archived_es_index
    end

    def delete_archived_es_index
      remove_es_document
    end

    def unlink_alerts
      Ams::UpdateTicketAlertsWorker.enqueue(display_id, :unlink_ticket)
    end

    class << self
      include Redis::TicketsRedis
      # Used to get the data while adding the Search Document - Search::V2::Operations::DocumentAdd
      def find_by(args = {})
        archived_row = Account.current.archived_tickets.find_by(ticket_id: args[:id]) if args[:id]
        return nil unless archived_row
        load_archived_associations(archived_row.display_id, archived_row)
      end

      def load_default_data(archived_ticket, ticket_meta_data, lego_record, for_export = false)
        ::Archival::ArchivalConstants::DEFAULT_META_FIELDS[base_class.name.to_sym].each do |default_field|
          archived_ticket[default_field] = ticket_meta_data[default_field.to_s]
        end
        ::Archival::ArchivalConstants::DEFAULT_MODEL_FIELDS[base_class.name.to_sym].each do |default_field|
          archived_ticket[default_field] = for_export ? lego_record[default_field.to_s] : lego_record.data[default_field]
        end
        ::Archival::ArchivalConstants::DEFAULT_SYMBOLIZING_FIELDS[base_class.name.to_sym].each { |default_field| archived_ticket[default_field]&.symbolize_keys! }
      end

      def load_custom_field_data(id_vs_colname, lego_association_data, association_row, custom_association_convertor = nil)
        lego_association_data.each do |key, value|
          next if key == "nested_fields"
          if Import::CustomField::JSON_FIELD_DATA_COLUMNS.include?(key)
            association_row.safe_send("#{key}=", load_json_field_data(value, id_vs_colname)) rescue nil
          else
            new_attr_key = id_vs_colname[key] || key
            association_row.safe_send("#{new_attr_key}=", converted_custom_field_value(key, value, custom_association_convertor)) rescue nil
          end
        end
      end

      def converted_custom_field_value(key, value, custom_association_convertor)
        custom_association_convertor&.key?(key.to_sym) ? custom_association_convertor[key.to_sym]&.call(value) : value
      end

      def load_json_field_data(value, id_vs_colname)
        value.each_with_object({}) do |(text_fld_id, text_fld_value), field_col_json|
          next if id_vs_colname[text_fld_id].nil?
          field_col_json[id_vs_colname[text_fld_id]] = text_fld_value
        end
      end

      def load_nested_field_data(nestedIdVsColName, lego_association_data, association_row)
        lego_association_data["nested_fields"].each do |key, value|
          new_attr_key = nestedIdVsColName[key] || key
          association_row.safe_send("#{new_attr_key}=", value) rescue nil
        end
      end

      def load_archived_associations(ticket_display_id, archived_row = nil, lego_record = nil)
        begin
          archived_row ||= Account.current.archived_tickets.from_non_archived_workspaces.find_by(display_id: ticket_display_id)
          archived_ticket = new({ tkt_id: archived_row.ticket_id, tkt_display_id: archived_row.display_id})
          lego_entity_id = Account.current.ticket_archival_lego_entityid_from_cache
          lego_record ||= lego_archived_record(archived_row, lego_entity_id)
          ticket_meta_data = JSON.parse(lego_record.data[:ticket_meta_data])
          load_default_data(archived_ticket, ticket_meta_data, lego_record)
          clob_data = JSON.parse(lego_record.data[:association_data])
          serialize_the_association(clob_data, archived_ticket)
          archived_ticket
        rescue => e
          Rails.logger.info "Error occurred while loading archived ticket for account_id: #{Account.current.id} , ticket_display_id: #{ticket_display_id}, exception: #{e.message}"
          NewRelic::Agent.notice_error(e, custom_params: { description: "Error occurred while loading archived ticket for account_id: #{Account.current.id}, ticket_display_id: #{ticket_display_id}" })
        end
      end

      def load_archived_associations_for_export(lego_record)
        ticket_meta_data = JSON.parse(lego_record['ticket_meta_data'])
        clob_data = JSON.parse(lego_record['association_data'])
        archived_ticket = new({ tkt_id: lego_record['id'], tkt_display_id: ticket_meta_data['display_id']})
        load_default_data(archived_ticket, ticket_meta_data, lego_record, true)
        serialize_the_association(clob_data, archived_ticket)
        archived_ticket
      end

      def serialize_the_association(clob_data, archived_ticket)
        id_vs_colname, nestedid_vs_colname = load_field_hash
        ::Archive::Core::Ticket::ASSOCIATIONS_TO_SERIALIZE.each do |association_name|
          lego_association_data = clob_data[association_name.to_s]
          archived_ticket.safe_send("#{association_name}=", nil) if lego_association_data.nil?
          next unless lego_association_data
          association_row = archived_ticket.safe_send(association_name)
          association_row.tickets = archived_ticket if association_row.respond_to?(:tickets=)
          association_row.flexifield_set = archived_ticket if association_row.respond_to?(:flexifield_set=)
          custom_association_convertor = custom_data_convertor.dig(association_name)
          load_custom_field_data(id_vs_colname, lego_association_data, association_row, custom_association_convertor)
          load_nested_field_data(nestedid_vs_colname, lego_association_data, association_row)
        end
      end

      # this will fetch only default fields. So, no lego call is made
      def load_archived_associations_from_db(conditions = [])
        arch_tickets = Account.current.archived_tickets.permissible(User.current).where(conditions)
        tkt_db_columns = Helpdesk::Ticket.columns
        arch_objects = arch_tickets.each_with_object([]) do |archived_row, arch_objects|
          archived_ticket = new({ tkt_id: archived_row.ticket_id, tkt_display_id: archived_row.display_id})
          tkt_db_columns.each { |col_entry| archived_ticket[col_entry.name] = archived_row[col_entry.name] if col_entry.name != 'id' }
          arch_objects << archived_ticket
        end
      end

      def get_sudo_archived_object(archived_row)
        tkt_db_columns = Helpdesk::Ticket.columns
        archived_ticket = new({ tkt_id: archived_row.ticket_id, tkt_display_id: archived_row.display_id, load_associations: false})
        tkt_db_columns.each { |col_entry| archived_ticket[col_entry.name] = archived_row[col_entry.name] if col_entry.name != 'id' }
        archived_ticket.access_token_val = archived_row.access_token
        archived_ticket
      end

      def lego_archived_record(archived_row, lego_entity_id)
        lego_archived_redis_key = Redis::RedisKeys::LEGO_ARCHIVED_RECORD % { account_id: Account.current.id, ticket_id: archived_row.ticket_id }
        lego_record_data = get_tickets_redis_key(lego_archived_redis_key)
        return Marshal.load(lego_record_data) if lego_record_data
        set_lego_record_redis_key(lego_archived_redis_key, archived_row, lego_entity_id)
      end

      private

      def load_field_hash
        idVsColName = {}
        nestedIdVsColName = {}
        Account.current.all_ticket_custom_fields.each do |ticket_field|
          next if ticket_field.field_type == 'nested_child' || ticket_field.field_type == 'category_child'
          populatehash(ticket_field, idVsColName, nestedIdVsColName)
          ticket_field.nested_ticket_fields.each do |nested_field|
            populatehash(nested_field, idVsColName, nestedIdVsColName, ticket_field)
          end
        end
        [idVsColName, nestedIdVsColName]
      end

      def populatehash(field_entry , idVsColName, nestedIdVsColName, parent_field = nil)
        col_name = field_entry.prefered_col_name
        if parent_field
          nestedIdVsColName[field_entry.id.to_s] = col_name
        else
          idVsColName[field_entry.id.to_s] = col_name
        end
      end

      def custom_data_convertor
        ::Archive::Core::Ticket::CUSTOM_DATA_CONVERTOR
      end

      def set_lego_record_redis_key(lego_archived_redis_key, archived_row, lego_entity_id)
        lego_record_data = lego_archived_entity(archived_row, lego_entity_id)
        set_tickets_redis_key(lego_archived_redis_key, Marshal.dump(lego_record_data), 90) if lego_record_data && Thread.current[:is_from_migration]
        lego_record_data
      end

      def lego_archived_entity(archived_row, lego_entity_id)
        Lego::ArchivedRecord.find(archived_row.lego_uuid, lego_entity_id.to_i, { include: 'clob-fields' })
      end
    end

    def included_in_to_emails?(from_email)
      archived_row = Account.current.archived_tickets.find_by(ticket_id: id)
      (archived_row.meta_data[:to_emails] || []).select{ |email_id| email_id.downcase.include?(from_email.downcase) }.present?
    end

    def archive_ticket?
      true
    end
  end
end
