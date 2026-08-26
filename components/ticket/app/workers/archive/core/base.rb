# frozen_string_literal: true

# Base class for archiving a ticket
module Archive
  module Core
    class Base

      def associations_to_serialize(data = nil)
        @associations_to_serialize ||= data
      end

      def associations_to_modify(data = nil)
        @associations_to_modify ||= data
      end

      def archive_model(data = nil)
        @archive_model ||= data
      end

      def raw_mysql_table_association(data = nil)
        @raw_mysql_table_association ||= data
      end

      def foreign_key_columns(data = nil)
        @foreign_key_columns ||= data
      end

      def associations_scope(data = nil)
        @associations_scope ||= data
      end

      private
      def mysql_table_delete(table_name, pk_id, account_id)
        ActiveRecord::Base.connection.execute("delete from #{table_name} where id=#{pk_id} and account_id=#{account_id}")
        delete_table_association(table_name, pk_id, account_id)
        true
      end

      def delete_table_association(table_name, ticket_id, account_id)
        raw_mysql_table_association.each do |dep_table_name|
          fk_col_name = foreign_key_columns[dep_table_name.to_sym] || foreign_key_columns[:default_column]
          ActiveRecord::Base.connection.execute("delete from #{dep_table_name} where account_id=#{account_id} and #{fk_col_name}=#{ticket_id}")
        end
      end

      def association_data_of_object(data)
        if data.is_a?(Array)
          Array(data).collect { |d| hash_data_of_object(d) }
        else
          hash_data_of_object(data)
        end
      end

      def hash_data_of_object(data)
        data.attributes
      end

      # updating association for dependent tables
      # Ex: For helpdesk_notes entries, notable_id will updated to Archived ticket id and notable_type will updated to Helpdesk::ArchivedDB::Ticket
      def modify_association(base_obj, from_association, to_association, archive_table)
        associations_to_modify.each do |association, value|
          if association.eql?(:time_sheets) && Account.current.advanced_time_tracking? && base_obj.respond_to?(:tt_handle_parent_workable_type_update)
            base_obj.tt_handle_parent_workable_type_update(from_association, to_association)
            next
          end

          base_obj.send(association).unscope(:includes).select(:id).find_in_batches(batch_size: 300) do |records|
            table_name = records.first.class.table_name
            ActiveRecord::Base.connection.execute("update #{table_name} set #{value}_type='#{to_association}' where id in (#{records.collect(&:id).join(',')}) and account_id=#{base_obj.account_id}")
          end
        end
      end
    end
  end
end