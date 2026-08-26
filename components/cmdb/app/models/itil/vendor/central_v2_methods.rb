# frozen_string_literal: true

class Itil::Vendor
  module CentralV2Methods
    extend ActiveSupport::Concern

    def store_model_changes
      @model_changes.merge!({flexifield_changes: get_flexifield_changes}) if flexifield_changed?
      @model_changes.merge!(address_changes) if address_changed?
    end

    def address_changed?
      address&.changed? || address&.previous_changes.present?
    end

    def flexifield_changed?
      flexifield_0.changed? || flexifield_1.changed?
    end

    def get_flexifield_changes
      # flexifield_1 changes are available as blob=>{[cf_blob01: 'sample_text'], [cf_blob01: 'sample']}
      # Made it consistent with flexifield_0 changes
      blob_changes = {}
      value_arr = flexifield_1.changes[:blob]
      if value_arr.present?
        if value_arr.first
          value_arr.last.each do |k, v|
            blob_changes[k] = [value_arr[0][k], v ] unless value_arr[0][k] == v
          end
        else
          value_arr.last.each do |k, v|
            blob_changes[k] = [nil, v]
          end
        end
      end
      flexifield_0.changes.merge(blob_changes)
    end

    def address_changes
      # Address gets saved before vendor during update call(if already an address is present), so used changes and previous_changes
      address.changes.merge(address.previous_changes).each_with_object({}) do |(key, value), hash|
        next if %W(account_id addressable_type updated_at addressable_id).include? key
        (key == 'address1') ? hash['address'] = value : hash["#{key}"] = value
      end
    end

    def custom_field_hash_v2
      fields = Account.current.vendor_custom_fields_from_cache || []
      fields.each_with_object([]) do |cf, arr|
        arr.push({
          name: cf.name,
          column: cf.column_name,
          label: cf.label,
          value: get_custom_field_value(cf),
          type: cf.parse_field_type
        })
      end
    end

    def get_custom_field_value(field)
      field.dropdown? ? field.get_choice(custom_field["#{field.name}"]) : field.decimal? ? custom_field["#{field.name}"]&.to_f : custom_field["#{field.name}"]
    end

    def fetch_choice(column_name, choice_id)
      field = custom_form.find_field_by_column_name(column_name).first
      return field.get_choice(choice_id) if field.present?
    end

    def collect_model_changes
      super
      collect_custom_field_changes if @central_changes.key?(:flexifield_changes)
    end

    def collect_custom_field_changes
      custom_field_changes = {}
      name_mapping = custom_form&.name_mapping # Mapping custom field name instead of column name while collecting changes
      @central_changes[:flexifield_changes].each do |column_name, field_values|
        next unless column_name.start_with?('cf')
        if column_name.start_with?('cf_number')
          custom_field_changes["#{name_mapping[column_name]}"] = ["#{fetch_choice(column_name, field_values.first)}", "#{fetch_choice(column_name, field_values.last)}"]
        else
          custom_field_changes["#{name_mapping[column_name]}"] = field_values
        end
      end
      @central_changes.delete(:flexifield_changes)
      @central_changes.merge!(custom_fields: custom_field_changes) if custom_field_changes.any?
    end

    def central_v2_operation
      from_discovery ? :create : super
    end

    def push_to_central_v2(params = collect_properties_v2)
      # central_service method is a private method, so defined here again. Used for vendor creation from discovery
      super
    end

    def collect_properties_v2(options = {})
      params = super
      unless from_discovery
        if destroyed?
          # Pushing only basic fields for destroy
          params[:central_properties] = blueprint.render_as_hash(self, view: :associated_skeleton)
        end
      else
        # Vendor Central push during vendor(publisher) creation from discovery
        # push_to_central_v2 call from discovery gets triggered after Vendor create. Hence, it will come as update call. Overidding it to push create changes
        dup_obj = dup
        dup_obj[:id] = id
        dup_obj[:created_at] = created_at
        dup_obj[:updated_at] = updated_at
        params[:central_changes][:model_changes] = dup_obj.changes
      end
      params
    end

    def parse_model_changes(_changes)
      return {} if _changes.empty?
      _changes.keys.each do |key|
        case key
        when :contact_name, :mobile, :phone, :description, :email, :city, :state, :zip, :country, :address
          _changes.delete(key) if _changes[key] && _changes[key].first.nil? && _changes[key].last.blank?
        when :custom_fields
          _changes[key].each do |k, v|
            _changes[key].delete(k) if v.first.nil? && v.last.blank?
          end
        else
        end
      end
      _changes
    end
  end
end
