# frozen_string_literal: true
module Filter
  module SupervisorFilterHelpers
    def prepare_condition_filters(time_filters, bcal)
      time_filters.each do |filter|
        filter[:value] = fetch_filter_value(filter, bcal)
        filter[:evaluate_on] = :ticket
      end
    end

    private

    def fetch_filter_value(filter, bcal)
      if bhr_cal_present?(bcal.id) && bhr_cal_value_present?(bcal.id, filter)
        @bhrs_cal[bcal.id][filter_key(filter)]
      elsif bhr_cal_present?(bcal.id) && custom_status_filter?(filter) && @bhrs_cal[bcal.id][custom_status_filter_key(filter)].present?
        @bhrs_cal[bcal.id][custom_status_filter_key(filter)]
      else
        bhrs_timestamp(filter[:name], filter[:value].to_i, bcal, filter[:operator], filter[:status_id])
      end
    end

    def bhr_cal_present?(bcal_id)
      @bhrs_cal[bcal_id].present?
    end

    def bhr_cal_value_present?(bcal_id, filter)
      @bhrs_cal[bcal_id][filter_key(filter)].present?
    end

    def filter_key(filter)
      "#{filter[:name]}_#{filter[:operator]}_#{filter[:value]}"
    end

    def custom_status_filter?(filter)
      filter[:name].eql?('hours_since_custom_status')
    end

    def custom_status_filter_key(filter)
      "#{filter[:name]}_#{filter[:operator]}_#{filter[:value]}_#{filter[:status_id]}"
    end

    def bhrs_timestamp(filter_name, evaluate_on_value, bcal, operator_val, status_val)
      business_hour = evaluate_on_value.business_hours
      business_hour.business_calendar_config = bcal
      bhrs_time_cal = in_bhrs(bcal) { business_hour.ago }
      # todo added log for debugging purpose
      @bhrs_cal[bcal.id] ||= {}
      if status_val.present?
        @bhrs_cal[bcal.id]["#{filter_name}_#{operator_val}_#{evaluate_on_value}_#{status_val}"] = bhrs_time_cal
      else
        @bhrs_cal[bcal.id]["#{filter_name}_#{operator_val}_#{evaluate_on_value}"] = bhrs_time_cal
      end
      Rails.logger.info("bhrs timestamp is: #{bhrs_time_cal}")
      bhrs_time_cal
    end
  end
end
