# frozen_string_literal: true
module Asset
  module AssociatedObjectsConcern
    extend ActiveSupport::Concern

    %W(ci_type department location group agent user workspace).each do |field|
      define_method("#{field}_hash") do
        data_hash = { id: get_field_id(field), name: get_field_name(field) }
        data_hash[:email] = safe_send("#{field}")&.email if %w(user agent).include?(field)
        data_hash
      end
    end

    def get_field_id(field)
      (field == 'workspace') ? safe_send("#{field}").display_id : safe_send("#{field}_id")
    end

    def get_field_name(field)
      (field == 'ci_type') ? safe_send("#{field}").label : safe_send("#{field}_name")
    end
  end
end
