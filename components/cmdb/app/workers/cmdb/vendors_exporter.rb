# frozen_string_literal: true

class Cmdb::VendorsExporter < Export::Exporter
  include Cmdb::CmdbHelper
  include FormatDates

  private

  def initialize(export_params)
    super export_params
  end

  def form_headers
    @fields.values
  end

  def batch_process(headers)
    @current_account.itil_vendors.find_in_batches do |items|
      add_to_records(headers, items)
    end
  end

  def get_fields_keys
    @fields.keys.flat_map { |i| i }
  end

  def export_fields
    csv_headers = []
    Cmdb::VendorFieldBlueprint.render_as_hash(@current_account.vendor_form.active_fields, view: :private_api).each do |field|
      csv_headers << { label: field[:label], value: field[:name], selected: field[:default] }
    end
    csv_headers.flat_map { |i| i }
  end

  def add_to_records(headers, items)
    @no_export_data = false
    @records ||= []
    ActiveRecord::Associations::Preloader.new(records: Array(items), associations: []).call
    dropdown_field_names = @current_account.vendor_form.custom_dropdown_fields.map { |f| [f.name, f.choices.map { |f| [f.id, f.value] }.to_h] }.to_h
    items.each do |item|
      record = []
      headers.each do |val|
        value = val.split("__")
        val = value.last
        data = item.send(val)
        data = dropdown_field_names[val][data.to_s] if dropdown_field_names.key?(val)
        if val == "address"
          data = CGI::unescapeHTML(data&.address1.to_s).gsub(/\s+/, ' ').strip
        end
        record << escape_html(strip_formula_injection(data))
      end
      @records << record
    end
  end
end
