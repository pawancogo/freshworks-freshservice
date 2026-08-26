class Helpdesk::RequesterTicketsExportWorker < Helpdesk::TicketsExportWorker

  protected

  def sql_conditions
    @sql_conditions ||= begin
      @index_filter =  Account.current.ticket_filters.new(Helpdesk::Filters::CustomTicketFilter::MODEL_NAME).deserialize_from_params(export_params)
      sql_conditions = @index_filter.sql_conditions(export_params)
      add_date_conditions(sql_conditions)
      unless shared_with_me_filter?
        add_requester_condition(sql_conditions)
        add_wf_filter_conditions(sql_conditions)
      end
      sql_conditions
    end
  end

  def add_date_conditions(sql_conditions)
    sql_conditions[0].concat(%( and helpdesk_tickets.created_at 
       between ? and ?
      ))
    sql_conditions.push(Time.zone.parse(export_params[:start_date]))
    sql_conditions.push(Time.zone.parse(export_params[:end_date]))
  end

  def joins
    []
  end

  def add_requester_condition(sql_conditions)
    if User.current.department_head? &&
        export_params[:conditions].present? &&
        if export_params[:conditions]['department_id'].is_a? Hash
          sql_conditions[0].concat(
            %(
               and helpdesk_tickets.#{TicketConstants::DEPARTMENT_ID_COLUMN} in (?)
            )
          )
        sql_conditions.push(export_params[:conditions]['department_id'].keys)
        elsif ((export_params[:conditions]['department_id'] != 0) && (Itil::DepartmentUser.where(user_id: User.current.id, department_id: export_params[:conditions]['department_id']).exists?))
          sql_conditions[0].concat(
            %(
               and helpdesk_tickets.#{TicketConstants::DEPARTMENT_ID_COLUMN} = ?
            )
          )
        sql_conditions.push(export_params[:conditions]['department_id'])
        end
        if Account.current.secret_groups_enabled?
          unaccessible_user_or_agent_group_ids = User.current.unaccessible_group_ids_for_user_or_agent
          unaccessible_user_or_agent_group_ids.insert(0, 0) if unaccessible_user_or_agent_group_ids.blank?
          sql_conditions[0].concat('and (requester_id = ? OR group_id NOT IN (?) OR group_id is NULL)')
          sql_conditions.push(User.current.id, unaccessible_user_or_agent_group_ids)
        end
    else #just a requester
      sql_conditions[0].concat(
        %(
           and helpdesk_tickets.requester_id = ? 
        )
      )
      sql_conditions.push(User.current.id)
    end
    return sql_conditions unless Account.current.secret_groups_enabled? && export_params[:original_user].present?
    sql_conditions[0].concat('and (group_id NOT IN (?) OR group_id is NULL)')
    sql_conditions.push(export_params[:original_user_unaccessible_group_ids])
  end

  def add_wf_filter_conditions(sql_conditions)
    current_fiter = export_params[:conditions]['filter'].to_sym
    conditions = ::Ticket::TicketsFilter.load_conditions(User.current, current_fiter)[current_fiter]
    return unless conditions.present?
    sql_conditions[0].concat(
      %(
        and helpdesk_tickets.#{conditions.shift}
      )
    )
    sql_conditions.concat(conditions)
  end

  def hash_url portal_url
    Rails.application.routes.url_helpers.download_file_url(@data_export.source,
              file_hash(@data_export.id),
              host: portal_url, 
              protocol: export_params[:protocol] || Account.current.url_protocol
            )
  end

  def permissible_tickets
    if shared_with_me_filter?
      User.current.shared_tickets
    else
      Account.current.tickets
    end
  end

  def shared_with_me_filter?
    export_params.dig(:conditions, 'filter').eql?(Ticket::TicketsFilter::SHARED_WITH_ME_FILTER)
  end

  def merge_file_string(file_string, format = 'csv')
    return file_string if !file_string.is_a?(Array)
    if format == "xlsx"
      merge_xlsx(file_string)
    else
      merge_csv(file_string)
    end
  end

  def merge_csv(file_string)
    header_included = false
    merged_lines = []
    file_string.each do |_key, value|
      lines = value.split("\n")
      if header_included
        lines.shift
      else
        header_included = true
      end
      merged_lines.concat(lines)
    end
    merged_lines.join("\n")
  end

  def merge_xlsx(packages)
    merged_package = Axlsx::Package.new
    merged_worksheet = merged_package.workbook.add_worksheet(name: "Sheet_0")
    header_included = false
    packages.each do |_key, package|
      add_rows_to_sheet(merged_worksheet, package, header_included)
      header_included = true
    end
    merged_package
  end

  def add_rows_to_sheet(merged_worksheet, package, header_included)
    package.workbook.worksheets.each do |sheet|
      header_included ?
        sheet.rows.drop(1).each { |row| merged_worksheet.add_row row.cells.map(&:value) } :
        sheet.rows.each { |row| merged_worksheet.add_row row.cells.map(&:value) }
    end
  end

  def safe_field_value(item, val)
    begin
      item.field_value(val, :value_as_str)
    rescue
      ""
    end
  end
end
