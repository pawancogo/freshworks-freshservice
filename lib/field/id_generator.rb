# frozen_string_literal: true

module Field
  # Generates next id (and optionally display_id for choices) by REPLACE INTO
  # id generator tables. Used by IdGeneratorConcern.
  class IdGenerator
    class << self
      # Inserts/replaces a row in the field id generator table and returns the new id.
      # @param table_name [String] e.g. 'formserv_field_id_generator' (used to resolve model via classify)
      # @param connection [ActiveRecord::ConnectionAdapters::AbstractAdapter] (kept for API compatibility)
      # @return [Integer] the new primary key id
      def next_field_id(table_name)
        account_id = Account.current.try(:id)
        replace_and_return_id!(table_name, account_id: account_id)
      end

      # Generates display_id via RedisDisplayId, REPLACE INTO the choice id generator table,
      # and returns both the new id and display_id.
      # @param table_name [String] e.g. 'formserv_field_choice_id_generator' (used to resolve model via classify)
      # @param redis_key [String] key passed to RedisDisplayId.increment
      # @param connection [ActiveRecord::ConnectionAdapters::AbstractAdapter] (kept for API compatibility)
      # @return [Hash] { id: Integer, display_id: Integer }
      def next_choice_id(table_name, redis_key)
        display_id = RedisDisplayId.increment(redis_key, 1)
        account_id = Account.current.try(:id)
        id = replace_and_return_id!(table_name, account_id: account_id, display_id: display_id)
        { id: id, display_id: display_id }
      end

      private

      def replace_and_return_id!(table_name, column_values)
        connection = model_for_table(table_name).connection
        columns_sql = column_values.keys.map { |c| connection.quote_column_name(c.to_s) }.join(', ')
        values_sql = column_values.values.map { |v| connection.quote(v) }.join(', ')
        sql = "REPLACE INTO #{connection.quote_table_name(table_name)} (#{columns_sql}) VALUES (#{values_sql})"
        connection.execute(sql)
        connection.exec_query('SELECT LAST_INSERT_ID()').rows.flatten.first.to_i
      end

      def model_for_table(table_name)
        table_name.to_s.classify.constantize
      end
    end
  end
end
