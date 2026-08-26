# Advanced search transformation module
#
class Search::KeywordSearch::Transform

  DEFAULT_FIELDS = [ 'requester_id', 'priority', 'tags', 'source', 'department_id', 'category', 'sub_category', 'item_category' ] 

  GROUP_AND_AGENT = ['responder_id', 'group_id' ]

  DATE_FIELDS = ['created_at', 'due_by', 'frDueBy']

  def initialize(filter_hash)
    # ! dclone method has been deprcated in ruby and does not work in local as some gems from test/dev environment install it explicitly thus
    # not fetching the REXML libraray from ruby. Tomorrow any gem which will have dependecy on rexml in prod/staging environment will break it.
    # if any this is being changed in this file please change this method as well.
    @filter_params = filter_hash.deep_dup
    @transformed_custom_fields ||= custom_string_fields
    @cf_strkeys     = (@filter_params.keys & @transformed_custom_fields.keys)
  end
  
  def transform
    parameters = Hash.new.tap do |searchparams|
      DEFAULT_FIELDS.each do |field|
        searchparams["filter_#{field}"] = @filter_params[field].to_s.split(',').join('","')
      end

      GROUP_AND_AGENT.each do |field|
        field_value_arr = @filter_params[field].to_s.split(',') 
        if field == 'responder_id'
          arr_index = field_value_arr.index("0")
          field_value_arr[arr_index] = User.current.id if arr_index
        end
        arr_index = field_value_arr.index("-1")
        field_value_arr[arr_index] = "0" if arr_index
        searchparams["filter_#{field}"] = field_value_arr.join('","')
      end
      DATE_FIELDS.each do |field|
        date_arr = process_date_value(@filter_params[field])
        if date_arr
          searchparams["filter_#{field}_start"] = date_arr[0].utc.iso8601
          searchparams["filter_#{field}_end"] = date_arr[1].utc.iso8601
        end
      end
      status_arr = @filter_params["status"].to_s.split(',')
      status_arr.concat(Helpdesk::TicketStatus.unresolved_statuses(Account.current).map(&:to_s)) if status_arr.delete("0")
      searchparams["filter_status"] = status_arr.uniq.join('","')
      searchparams["filter_ticket_type_id"] = (@filter_params["ticket_type"].to_s.split(',').collect { |type| TicketConstants::ESM_TICKET_TYPES_BY_NAME[type] }).join('","')
      searchparams["filter_cf_str"] = Array.new.tap do |cf_params|
        @cf_strkeys.each do |field|
          cf_params.push({
            cf_key: 'custom_dropdown_values',
            cf_val: transform_value(@filter_params[field].to_s.split(','), @transformed_custom_fields[field]).join('","')
          })
        end
      end 
    end
    parameters
  end
  
  private

    def process_date_value(date_value)
      return unless date_value
      if date_value.include?("-")
        dates = date_value.to_s.split("-").map { |dt| Time.zone.parse(dt) }
        dates[-1] = dates[-1].end_of_day if dates[-1]
        dates
      else
         case date_value
          when 'today'
            [Time.zone.now.beginning_of_day, Time.zone.now.end_of_day]
          when 'yesterday'
            [Time.zone.now.yesterday.beginning_of_day, Time.zone.now.yesterday.end_of_day]
          when 'week'
            [Time.zone.now.beginning_of_week, Time.zone.now]
          when 'month'
            [Time.zone.now.beginning_of_month, Time.zone.now]
          when 'two_months'
            [Time.zone.now.beginning_of_day.ago(2.months), Time.zone.now]
          when 'six_months'
            [Time.zone.now.beginning_of_day.ago(6.months), Time.zone.now]
          when "overdue"
            [Account.current.created_at, Time.zone.now]
          when "tomorrow"
            [Time.zone.now.tomorrow.beginning_of_day, Time.zone.now.tomorrow.end_of_day]
          end     
      end
    end

    def transform_value(values, field_id_to_level)
      separator = Search::Utils::FIELD_ID_VALUE_SEPARATOR
      values.map! { |value| "#{field_id_to_level[:field_id]}#{separator}#{field_id_to_level[:level]}#{separator}#{CGI.unescapeHTML(value)}" }
    end

    def custom_string_fields
      flexifield_entries_for_workspace.includes(:ticket_field, :nested_ticket_field).each_with_object({}) do |f_entry, res|
        res[f_entry.flexifield_name] = { field_id: f_entry.ticket_field&.id || f_entry.nested_ticket_field&.id, level: (f_entry.nested_ticket_field&.level || 1) } if f_entry.flexifield_coltype.eql?("dropdown")
      end
    end

    def flexifield_entries_for_workspace
      entries = Account.current.flexifield_def_entries
      ws_id = @filter_params['workspace_id']
      entries = entries.where(workspace_id: ws_id) if ws_id.present? && ws_id.to_s != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s
      entries
    end
  
end
