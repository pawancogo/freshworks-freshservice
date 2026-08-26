# frozen_string_literal: true
module Archive
  module Core
    class Ticket < Archive::Core::Entity
      include Archival::LegoUtil

      ASSOCIATIONS_TO_SERIALIZE = [:flexifield, :ticket_additional_data, :multi_select_values, :non_filterable_data,
                           :ticket_body, :ticket_states, :schema_less_ticket, :task_dependency].freeze

      ASSOCIATIONS_TO_MODIFY = {itil_tasks: 'taskable', attachments: 'attachable', time_sheets: 'workable', notes: 'notable',
                                approvals: 'approvable', tag_uses: 'taggable', cmdb_requests: 'requestable', cmdb_impacted_services: 'requestable',
                                application_requests: 'requestable', survey_results: 'surveyable',
                                cloud_files: 'droppable', activities: 'notable', itil_module_mappings: 'primary_item'}.freeze

      ARCHIVED_MODEL = 'Helpdesk::ArchivedDB::Ticket'

      HELPDESK_TICKET_MODEL = 'Helpdesk::Ticket'

      RAW_MYSQL_TABLE_ASSOCIATION = ['flexifields', 'helpdesk_ticket_additional_data', 'helpdesk_ticket_ms_values', 'helpdesk_ticket_text_field_data',
                           'helpdesk_ticket_bodies', 'helpdesk_ticket_states', 'helpdesk_schema_less_tickets', 'itil_task_dependencies'].freeze

      UPDATE_ARCHIVED_FLAG = ['itil_ticket']

      ASSOCIATIONS_SCOPE = {
        ticket_body: :unscoped_ticket_body,
        schema_less_ticket: :unscoped_schema_less_ticket
      }

      FOREIGN_KEY_COLUMNS = {
        flexifields: 'flexifield_set_id',
        itil_task_dependencies: 'taskable_id',
        default_column: 'ticket_id'
      }.freeze

      CUSTOM_DATA_CONVERTOR = {
        schema_less_ticket: {
          text_tc01: ->(hash) { hash.symbolize_keys! },
          text_tc02: ->(hash) {
            PARSE_DATES.each do |dkey|
              date = hash&.dig(dkey)
              hash[dkey] = Time.parse(date).utc rescue '' if date
            end
            return hash
          },
          text_tc04: ->(hash) { hash.deep_symbolize_keys! }
        }
      }

      FORMAT_DATE_TIME_FIELDS = {
        ticket: ->(hash) {
          [:due_by, :frDueBy, :created_at, :updated_at].each do |date_time_field|
            hash[date_time_field] = hash[date_time_field].utc().strftime(::Itil::BusinessObject::BoConstants::LEGO_DATE_TIME_FORMAT) if hash[date_time_field].present?
          end
        },
        schema_less_ticket: -> (hash) {
          PARSE_DATES.each do |dkey|
            date = hash&.dig('text_tc02', dkey)
            hash['text_tc02'][dkey] = date.strftime(LEGO_DATE_TIME_FORMAT_WITH_PRECESSION) rescue '' if date
          end
        }
      }

      def initialize(args = nil)
        # set the needed data for archival
        associations_to_serialize(ASSOCIATIONS_TO_SERIALIZE)
        associations_to_modify(ASSOCIATIONS_TO_MODIFY)
        return unless args.nil? || (args.key?(:unarchived) && !args[:unarchived])
        archive_model(ARCHIVED_MODEL)
        raw_mysql_table_association(RAW_MYSQL_TABLE_ASSOCIATION)
        foreign_key_columns(FOREIGN_KEY_COLUMNS)
        associations_scope(ASSOCIATIONS_SCOPE)
        @colnameVsfieldIds = {}
        @nestedVsParentCols = {}
        Account.current.all_ticket_custom_fields.each do |ticket_field|
          next if (ticket_field.field_type == 'nested_child' || ticket_field.field_type == 'category_child')
          populatehash(ticket_field)
          ticket_field.nested_ticket_fields.each do |nested_field|
            populatehash(nested_field, ticket_field)
          end
        end
      end

      def create_archive_ticket(ticket)
        create_archive_entity(ticket)
      end

      def unarchive_ticket(ticket)
        lego_entity_id = Account.current.ticket_archival_lego_entityid_from_cache
        begin
          ActiveRecord::Base.transaction do
            # preloading notes
            ticket.notes.load
            # inserting ticket details back in one to one mapping tables & insert into helpdesk_tickets
            insert_tickets_data(ticket)

            # updating ticket data back in polymorphic one to many mapping tables.
            handle_associations_modification(ticket)

            # deleting archived_ticket
            delete_archived_ticket_and_update_flag(lego_entity_id, ticket)
          end
          # handle central dependencies
          handle_central_dependency(ticket)
        rescue Lego::Errors::RecordNotFoundError => e
          Rails.logger.info "Exception occurred while deleting lego record ticket_id: #{ticket.id} for account_id: #{Account.current.id}, lego_entity_id: #{lego_entity_id}, message: #{e.message}"
          NewRelic::Agent.notice_error(e)
          return false
        rescue => e
          Rails.logger.info "Exception occurred while unarchiving ticket_id: #{ticket.id} for account_id: #{Account.current.id}, lego_entity_id: #{lego_entity_id}, message: #{e.message}"
          NewRelic::Agent.notice_error(e)
          return false
        end
        true
      end

      def insert_tickets_data(ticket)
        associations_to_serialize.each do |association_name|
          association_name = ticket.safe_send(association_name)
          next if association_name.nil?
          association_attrs = association_name.attributes.except("id")
          timestamp = Time.current
          association_attrs['updated_at'] = timestamp if association_name.class.columns_hash.key?('updated_at')
          association_name.class.insert(association_attrs)
        end
        ticket.class.insert(ticket.attributes.merge(updated_at: Time.zone.now))
      end

      def handle_associations_modification(ticket)
        modify_association(ticket, ticket.class.name, HELPDESK_TICKET_MODEL, ticket.class.table_name.to_sym)
      end

      def handle_central_dependency(archived_ticket)
        helpdesk_ticket = Account.current.tickets.find_by(id: archived_ticket.id)
        helpdesk_ticket && remove_archived_entities(archived_ticket, helpdesk_ticket) && helpdesk_ticket.restore_unarchived_entities
      end

      def delete_archived_ticket_and_update_flag(lego_entity_id, ticket)
        archived_ticket = Account.current.archived_tickets.find_by(display_id: ticket.display_id)
        archived_ticket.delete
        # updating archived flags to false
        update_archived_flag_for_related_tables(ticket, false)
        # deleting lego record
        Lego::ArchivedRecord.delete(lego_entity_id, archived_ticket.lego_uuid)
      end

      def update_mapping_entry_in_fs(ticket, lego_record)
        begin
          # update in freshservice end
          archived_table_columns = Set.new(Helpdesk::ArchivedDB::Ticket.column_names)
          ticket_json = Helpdesk::Ticket.columns.each_with_object({}) { |col_entry, ticket_json| ticket_json[col_entry.name] = ticket[col_entry.name] if col_entry.name != 'id' && archived_table_columns.include?(col_entry.name) }
          meta_json = {subject: ticket.subject, source: ticket.source, priority: ticket.priority, impact: ticket.impact,
                       urgency: ticket.urgency, ticket_created_at: ticket.created_at, ticket_updated_at: ticket.updated_at,
                       ticket_closed_at: ticket.closed_at, status_details: ticket.ticket_sla_status,
                       to_email: ticket.to_email, to_emails: ticket.to_emails, email_config_id: ticket.email_config_id, cc_email: ticket.cc_email, import_id: ticket.import_id
                      }
          @archived_row = Helpdesk::ArchivedDB::Ticket.create(ticket_json.merge({
                                                  ticket_id: ticket.id,
                                                  lego_uuid: lego_record.id,
                                                  meta_data: meta_json,
                                                  access_token: ticket.schema_less_ticket.access_token,
                                                  archived_at: Time.now
                                                }))
        rescue ActiveRecord::RecordNotUnique => e
          Rails.logger.info "Duplicate record encountered while adding ticket archival lego mapping entry to FS- account_id: #{Account.current.id}, ticket_id: #{ticket.id}, message: #{e.message}"
          update_archived_ticket_lego_uuid(ticket.id, lego_record.id)
        rescue => e
          Rails.logger.info "exception occurred while adding ticket archival lego mapping entry to FS- account_id: #{Account.current.id}, ticket_id: #{ticket.id}, message: #{e.message}"
          return nil
        end
        lego_record
      end

      def update_archived_flag_for_related_tables(ticket, val = true)
        UPDATE_ARCHIVED_FLAG.each do |table_name|
          related_table_entry = ticket.safe_send(table_name)
          related_table_entry.update_columns(archived: val)
        end
      end

      def update_archived_ticket_lego_uuid(ticket_id, lego_uuid)
        archived_ticket = Helpdesk::ArchivedDB::Ticket.where(ticket_id: ticket_id, account_id: Account.current.id).first
        return if archived_ticket&.lego_uuid.eql?(lego_uuid)
        Helpdesk::ArchivedDB::Ticket.where(ticket_id: ticket_id).update_all(lego_uuid: lego_uuid)
      end

      private

      def remove_archived_entities(archived_ticket, helpdesk_ticket)
        # generating common event_uuid for both search and central for archived_ticket_destroy
        archived_ticket.event_uuid = archived_ticket.generate_event_id
        helpdesk_ticket.event_uuid = archived_ticket.event_uuid
        # archived_note_destroy and archived_requested_item_destroy
        [:notes, :requested_catalog_items].each do |dependent_model|
          archived_ticket.safe_send(dependent_model).each_slice(100) do |batch|
            batch.each do |record|
              next if dependent_model == :notes && record.meta?
              record.generate_event_id
              record.push_unarchived_central_payload
              record.remove_es_document
            end
          end
        end
        # archived_ticket_destroy
        archived_ticket.delete_archived_es_index
        helpdesk_ticket.push_unarchived_central_payload
      end

      def populatehash(field_entry , parent_field = nil)
        col_name = field_entry.prefered_col_name
        if parent_field
          parent_field_id = parent_field.id
          @nestedVsParentCols[parent_field_id] ||= {}
          @nestedVsParentCols[parent_field_id][field_entry.id] = col_name
        else
          @colnameVsfieldIds[col_name] = field_entry.id
        end
      end
    end
  end
end
