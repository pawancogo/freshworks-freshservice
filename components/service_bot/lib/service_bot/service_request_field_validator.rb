# frozen_string_literal: true

module ServiceBot
  class ServiceRequestFieldValidator
    def initialize(params:)
      @params = params
      @account = Account.current
    end

    def valid?
      item && all_mandatory_fields_passed? && valid_fields.size.eql?(passed_fields.size)
    end

    def valid_fields
      return {} if item.blank? || passed_fields.blank?
      @_valid_fields ||= passed_fields.select do |field_map|
        valid_value?(field_map)
      end
    end

    def valid_label_field_values
      valid_fields.each_with_object([]) do |field_map, output|
        field = item_fields_map[field_map[:name]]
        next unless field
        output.push({
          name: field.name,
          label: field.label,
          value: field_value(field, field_map[:value])
        })
      end
    end

    def item_fields_map
      @_item_fields_map ||= item.mandatory_fields.index_by(&:name)
    end

    private

    def field_value(field, value)
      case
      when field.service_field_type.eql?(:custom_date_time) && field.date_only?
        SlackBlockKitHelpers::DateFormatter.formated_date(Date.parse(value), format: :short_day_with_week)
      when field.service_field_type.eql?(:custom_date_time)
        SlackBlockKitHelpers::DateFormatter.formated_date(DateTime.parse(value), format: :short_day_with_month_and_time)
      when field.service_field_type.eql?(:custom_checkbox)
        ActiveModel::Type::Boolean.new.cast(value) ? I18n.t('plain_yes') : I18n.t('plain_no')
      else
        value
      end
    end

    def all_mandatory_fields_passed?
      (item.mandatory_fields.map(&:name) - passed_fields_map.keys).empty?
    end

    def passed_fields_map
      (passed_fields.each_with_object({}) { |field_map, output| output[field_map[:name]] = field_map[:value] })
    end

    def item
      @_item ||= @account.catalog_items.active.visible.visible_to_user(User.current).find_by(id: item_id)
    end

    def valid_value?(field_map)
      return false unless item_fields_map[field_map[:name]]
      ServiceBot::Validations::FieldValidator.new(field: item_fields_map[field_map[:name]], value: field_map[:value]).valid?
    end

    def passed_fields
      intent_meta[:fields]
    end

    def item_id
      intent_meta[:service_item_id]
    end

    def intent_meta
      @_intent_meta ||= @params[:responses].first[:intent_meta]
    end
  end
end
