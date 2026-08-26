class Change::ChangeWindowDrop < BaseDrop
  FIELD_LIST = %i(subject planned_start_date planned_end_date change_type_name priority_name risk_type impact_name)
  DATE_FIELDS = %i(planned_start_date planned_end_date)

  def name
    @source.name
  end

  def description
    @source.description
  end

  def start_time
    in_account_time_zone(@source.start_time)
  end

  def end_time
    in_account_time_zone(@source.end_time)
  end

  def change_list
    return "" unless @source.cab_meeting?
    render_change_list
  end

  private

  def render_change_list
    return "<b>No Changes have been associated yet </b>" if @source.cab_agenda.empty?
    header = '</br><div> <table border="1"><thead><tr><td style="width: 7%"><b>Change ID</b></td>'
      header.concat '<td style="width: 22%;"><b>Subject</b></td>'
      header.concat '<td style="width: 14%"><b>Planned Start Date</b></td> <td style="width: 14%"><b>Planned End Date</b></td>'
      header.concat '<td style="width: 10%"><b>Change Type</b></td>'
      header.concat '<td style="width: 4%"><b>Priority</b></td><td style="width: 4%"><b>Risk</b></td>'
      header.concat '<td style="width: 4%"><b>Impact</b></td><td style="width: 20%;"><b>Comments</b></td></tr></thead>'
      header.concat '<tbody>'

    @source.cab_agenda.includes(:itil_change).each do |agenda|
      change = agenda.itil_change
      link = Rails.application.routes.url_helpers.safe_send("itil_change_url", change.display_id , host: Account.current.host,
                                                            protocol: Account.current.url_protocol)
      header.concat("<tr>")
      header.concat("<td> <a target='_blank' href='#{link}'>##{change.human_display_id}</a> </td>")
      FIELD_LIST.each do |f|
        DATE_FIELDS.include?(f) ? header.concat("<td> #{in_account_time_zone(change.safe_send(f))} </td>") : header.concat("<td> #{change.safe_send(f)} </td>")
      end
      header.concat("<td> #{agenda.comments} </td>")
      header.concat("</tr>")
    end
    header.concat('</tbody></table> </div>')
    header
  end

  def in_account_time_zone(time)
    time = time&.in_time_zone(Account.current.time_zone)
    time&.strftime(Account.current.date_type(:short_day_with_time_and_zone))
  end
end
