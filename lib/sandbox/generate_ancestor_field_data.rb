# frozen_string_literal: true
class Sandbox::GenerateAncestorFieldData
  include Sandbox::SandboxMapperUtil

  def initialize(prod_field_data, sandbox_field_data)
    @prod_fields = prod_field_data[:fields] || []
    @sandbox_fields = sandbox_field_data[:fields] || []
    @ancestor_field_data = prod_field_data.deep_dup
  end

  def perform
    ids = collect_field_ids(@prod_fields)
    ids.concat(collect_field_ids(@sandbox_fields))
    marked_changes = execute_on_sandbox_mapper(:find_list, { sb_record_id: ids })

    return @ancestor_field_data if marked_changes.blank?

    ancestor_fields = @ancestor_field_data[:fields] = @sandbox_fields.deep_dup
    marked_changes.each do |smd|
      field_id = smd.sb_record_id
      case smd.mapper_key
      when 'added'
        delete_field_by_id(ancestor_fields, field_id)
      when 'deleted'
        prod_field = get_field_by_id(@prod_fields, field_id)
        next if prod_field.blank?
        ancestor_fields << prod_field.deep_dup
      when 'modified'
        prod_field = get_field_by_id(@prod_fields, field_id)
        ancestor_field = get_field_by_id(ancestor_fields, field_id)
        next unless prod_field.present? && ancestor_field.present?
        ancestor_field.deep_merge!(prod_field.deep_dup)
      end
    end

    @ancestor_field_data
  end

  def get_field_by_id(fields, id)
    fields.detect { |field| field[:id] == id }
  end

  def delete_field_by_id(fields, id)
    fields.delete_if { |field| field[:id] == id }
  end

  def collect_field_ids(fields)
    fields.each_with_object([]) do |field, out|
      out << field[:id]
      out.concat(collect_field_ids(field[:fields])) if field[:fields].present?
    end
  end
end
