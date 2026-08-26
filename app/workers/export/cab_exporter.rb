# frozen_string_literal: true

class Export::CabExporter < Export::Exporter
  def form_headers
    @fields.values
  end

  def export_data(records = [])
    @no_export_data = true
    @records = records
    batch_process
    @records
  end

  def batch_process
    @current_account.cabs.find_in_batches(batch_size: 200) do |items|
      add_to_records(items)
    end
  end

  def add_to_records(items)
    @no_export_data = false
    ActiveRecord::Associations::Preloader.new(records: Array(items), associations: { agent_groups: [:user] }).call
    items.each do |item|
      add_each_agent(item)
    end
  end

  def add_each_agent(item)
    item.agent_groups.each do |agent|
      @records << @fields.keys.each_with_object([]) do |header, result|
        case header
        when 'name'
          data = item.name
        when 'description'
          data = item.description
        when 'member_email'
          data = agent.user.email
        when 'member_name'
          data = agent.user.name
        when 'date_added'
          data = agent.created_at.to_date
        end
        result << escape_html(strip_formula_injection(data))
      end
    end
  end
end
