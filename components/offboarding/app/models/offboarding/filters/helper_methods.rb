# frozen_string_literal: true
module Offboarding
  module Filters
    module HelperMethods
      private

      def users_join
        ' INNER JOIN users ON users.id = offboarding_requests.requester_id  and  users.account_id = offboarding_requests.account_id  '
      end

      def get_joins(all_conditions)
        all_joins = ['']
        all_joins[0] += users_join if order.eql? 'initiator'
        all_joins
      end

      def order_clause
        @order_clause ||= begin
          order_columns = order
          order_parts = order_columns.split('.')
          if order.eql? 'initiator'
            { 'users.name' => order_type, 'users.string_uc02' => order_type }
          elsif order.eql? 'status'
            order_by_status
          else
            if order_parts.size > 1
              { "#{order_parts.first.camelcase.constantize.table_name}.#{order_parts.last}" => order_type }
            else
              { "#{model_class_name.constantize.table_name}.#{order_parts.first}" => order_type }
            end
          end
        end
      end

      def order_by_status
        status_order = [1, 3, 4, 2]
        { Arel.sql("FIELD(#{model_class_name.constantize.table_name}.status, #{ActiveRecord::Base.send(:sanitize_sql_array, status_order.join(','))})") => order_type }
      end

      def handle_special_values(condition)
        type = condition.key.to_s
        return if %w(requester_id ticket_id).exclude?(type)
        values = condition.container.value.split(','.freeze)
        if values.include?('0'.freeze)
          values.delete('0'.freeze)
          values << convert_special_values(type.to_sym)
        end
        values = parse_parent_ticket_display_id(values) if type == 'ticket_id'
        condition.container.values[0] = values.join(','.freeze)
      end

      def convert_special_values(type)
        case type
        when :requester_id
          User.current.id.to_s
        end
      end

      def parse_parent_ticket_display_id(human_display_ids)
        display_ids = []
        human_display_ids.each do |human_display_id|
          id_arr = human_display_id.split('SR-')
          if id_arr[1].present?
            display_ids << id_arr[1].to_i
          else
            display_ids << id_arr[0].to_i
          end
        end
        return ticket_id_by_display_id(display_ids)
      end

      def ticket_id_by_display_id(display_id)
        Account.current.tickets.where(display_id: display_id).ids
      end

      def process_conditions(all_sql_conditions)
        condition_at(0)
        0.upto(size - 1) do |index|
          condition = condition_at(index)
          handle_special_values(condition)
          sql_condition = condition.container.sql_condition
          raise Wf::FilterException.new("Unsupported operator for container #{condition.container.class.name}") unless sql_condition
          if all_sql_conditions[0].size > 0
            new_condition = build_new_condition(condition)
            all_sql_conditions[0] += new_condition
          end
          new_condition = sql_condition[0]
          all_sql_conditions[0] += new_condition
          sql_condition[1..-1].each do |c|
            all_sql_conditions << c
          end
        end

        all_sql_conditions
      end

      def fetch_req_filter_conditions(params)
        if params[:data_hash].blank?
          default_filter_hash(params[:filter_name])
        else
          params[:data_hash].kind_of?(Array) ? params[:data_hash] : ActiveSupport::JSON.decode(params[:data_hash])
        end
      end

      def build_new_condition(condition)
        match_sym = match.to_sym
        container_value = condition.container.values.include?('-2') && condition.container.class.name.split('::').last == 'Nil'
        (match_sym == :any || container_value) ? ' OR' : ' AND '
      end

      def set_model_class_name(params)
        self.model_class_name = params[:wf_model] if params[:wf_model]
      end

      def set_id(params)
        self.id = params[:wf_id].to_i if params[:wf_id].present?
      end

      def set_name(params)
        self.name = params[:filter_name].to_s.strip if params[:filter_name].present?
      end

      def set_additional_attributes(params)
        @group_by = params[:group_by]
        @raw_query = params[:raw_query]
        @using_pagy = params[:pagy] || false
      end

      def set_query_hash_and_conditions(params)
        action_hash = fetch_req_filter_conditions(params)
        self.query_hash = action_hash
        action_hash.each do |filter|
          add_condition(filter['condition'], filter['operator'].to_sym, filter['value'])
        end
      end

      def set_user_id
        self.user_id = User.current.id
      end
    end
  end
end
