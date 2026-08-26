# frozen_string_literal: true

module Csat
  class SurveyTriggerValidation < ApiValidation
    attr_accessor :name, :description, :trigger_type, :survey_id, :channels, :survey, :event, :audience, :condition_data, :regulate, :survey_link_expiry_in_days, :reminder_days, :active, :channel_ids, :schedule

    validates :name, :trigger_type, :survey_id, :channels, :survey, :event, :audience, required: true, on: :create
    validates :schedule, required: true, on: :create, if: -> { trigger_type.eql?(SurveyTrigger.trigger_types['scheduled']) }
    validates :name, :survey_id, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
    validates :description, data_type: { rules: String, allow_nil: true, allow_blank: true }, custom_length: { maximum: Constants::MAX_DESC_LENGTH, message: :too_long_too_short }
    validates :trigger_type, custom_inclusion: { in: SurveyTrigger.trigger_types.values }
    validates :channels, data_type: { rules: Array, allow_nil: false }, array: { data_type: { rules: Hash }, hash: {
        id: { data_type: { rules: String, allow_nil: false } },
        type: { data_type: { rules: String, allow_nil: false }, custom_inclusion: { in: Constants::ALLOWED_CHANNEL_TYPES } },
        deleted: { data_type: { rules: 'Boolean' } },
        portal_content: { data_type: { rules: String }, custom_length: { minimum: 1, maximum: Constants::PORTAL_CONTENT_MAX_LIMIT } },
        button_placeholder_content: { data_type: { rules: String }, custom_length: { minimum: 1 } }
      }
    }
     validates :survey, data_type: { rules: Hash, allow_nil: false }, hash: {
      name: { data_type: { rules: String, allow_nil: false, required: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
      state: { data_type: { rules: String, allow_nil: false, required: true } },
      api_name: { data_type: { rules: String, allow_nil: false, required: true } },
      workspace_id: { data_type: { rules: String, allow_nil: false, required: true } }
    }
    validates :condition_data, { data_type: { rules: Hash, allow_nil: false }, hash: {
        all: { data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: Hash }, hash: {
          name: { data_type: { rules: String, allow_nil: false, required: true } },
          operator: { data_type: { rules: String, allow_nil: false, required: true } },
          value: { required: true }
        } } },
        any: { data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: Hash }, hash: {
          name: { data_type: { rules: String, allow_nil: false, required: true } },
          operator: { data_type: { rules: String, allow_nil: false, required: true } },
          value: { required: true }
        } } }
      }
    }
    validates :regulate, { data_type: { rules: Hash, allow_nil: false }, hash: {
      count: { custom_numericality: { only_integer: true, allow_nil: true, greater_than:0, less_than_or_equal_to: Constants::MAX_REGULATION_COUNT }},
      expiry: { custom_numericality: { only_integer: true, allow_nil: true, greater_than:0, less_than_or_equal_to: Constants::REGULATION_EXPIRY_LIMIT }},
    } }
    validates :survey_link_expiry_in_days, custom_numericality: { only_integer: true, allow_nil: true, greater_than:0, less_than_or_equal_to: Constants::REGULATION_EXPIRY_LIMIT }
    validates :reminder_days, { data_type: { rules: Array, allow_nil: true }, array: { data_type: { rules: Integer }, custom_length: { maximum: 3 } } }
    validates :event, data_type: { rules: Hash }, if: -> { trigger_type.eql?(SurveyTrigger.trigger_types['transactional']) }
    validates :event, data_type: { rules: String, allow_nil: false }, if: -> { trigger_type.eql?(SurveyTrigger.trigger_types['scheduled']) }
    validates :audience, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { trigger_type.eql?(Csat::SurveyTrigger.trigger_types['transactional']) }
    validates :audience, data_type: { rules: String, allow_nil: false }, if: -> { trigger_type.eql?(SurveyTrigger.trigger_types['scheduled']) }
    validates :active, data_type: { rules: 'Boolean' }, on: :quick_assign
    validates :survey_id, required: true, on: :delete_channels
    validates :channel_ids, data_type: { rules: Array, required: true }, array: { data_type: { rules: String } }, on: :delete_channels
    validates :schedule,
      data_type: { rules: Hash, allow_nil: true },
      hash: {
        start_date: { data_type: { rules: String, message: :invalid_date_params, required: true }},
        end_date: { data_type: { rules: String, message: :invalid_date_params, allow_nil: true }},
        schedule_time: { data_type: { rules: String }},
        week_occurrence: { data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: Constants::WEEK_OCCURRENCE }},
        ends_after: { custom_numericality: { only_integer: true, allow_nil: true, greater_than: 0, ignore_string: :allow_string_param } },
      }, if: -> { trigger_type.eql?(SurveyTrigger.trigger_types['scheduled'])
    }
    validate :validate_schedule_attributes, if: -> { trigger_type.eql?(SurveyTrigger.trigger_types['scheduled']) }
    validate :survey_trigger_limit, on: [:create, :update]
    validate :validate_survey_id, on: :delete_channels
    validate :validate_active_channel_presence, on: :quick_assign

    def initialize(request_params, item = nil, allow_string_param = nil)
      self.skip_hash_params_for_parameters = %w(channels survey event condition_data regulate schedule)
      @item = item
      super(request_params, item, allow_string_param)
      @trigger_type = item.trigger_type_before_type_cast if !request_params[:trigger_type] && item
    end

    private

    def survey_trigger_limit
      survey_trigger_limit = Itil::RedisKeys::CSAT_SURVEY_TRIGGER_LIMIT % { account_id: Account.current.id }
      survey_trigger_limit = $redis_others.get(survey_trigger_limit)&.to_i || Constants::MAX_SURVEY_TRIGGER_LIMIT
      current_survey_trigger_count = Account.current.survey_triggers.where(survey_id: survey_id).count
      current_survey_trigger_count += 1 if @item.nil? || survey_id != @item.survey_id
      return if current_survey_trigger_count <= survey_trigger_limit
      errors.add(:base, message: :survey_trigger_limit_exceeded, code: :survey_trigger_limit_exceeded, limit: survey_trigger_limit)
    end

    # delete_channels will be called during trigger edit when associated survey is changed. So validation is needed on the survey_id.
    def validate_survey_id
      errors.add(:survey_id, message: :invalid, code: :invalid_value) if @item.survey_id.eql?(survey_id)
    end

    def validate_schedule_attributes
      return if schedule.blank?
      return unless validate_frequency && validate_interval && validate_cutoff && send("validate_#{schedule[:frequency]}_frequency")
    end

    def validate_frequency
      errors.add(:frequency, code: :invalid_value) and return unless schedule[:frequency].is_a?(String) && Constants::SCHEDULE_FREQUENCY.include?(schedule[:frequency])
      true
    end

    def validate_interval
      errors.add(:interval, code: :invalid_value) and return unless schedule[:interval].is_a?(String)
      max_value = Constants.const_get("MAX_#{schedule[:frequency].upcase}")
      validate_range(:interval, schedule[:interval].to_i, max_value)
    end

    def validate_cutoff
      return if schedule[:ends_after].blank?
      max_value = Constants.const_get("MAX_#{schedule[:frequency].upcase}_CUTOFF")
      validate_range(:ends_after, schedule[:ends_after].to_i, max_value)
    end

    def validate_range(field, value, max_value)
      errors.add(field, message: :min_max_exceeded, min_value: 1, max_value: max_value) unless value.between?(1, max_value)
      true
    end

    # Dynamically generated validation for days, months, and weeks frequencies
    %w[days months weeks].each do |frequency|
      define_method("validate_#{frequency}_frequency") do
        case frequency
        when 'months'
          validate_months_attributes
        when 'weeks'
          validate_weeks_attributes
        else
          true # days frequency
        end
      end
    end

    # Dynamically define method for specific validations
    def validate_months_attributes
      week_occurrence = schedule[:week_occurrence]
      month_occurrence = schedule[:month_occurrence].to_i

      errors.add(:frequency, { message: 'week_occurrence or month_occurrence is mandatory', code: :invalid_value }) and return if week_occurrence.nil? && month_occurrence.zero?

      validate_day_list(week_occurrence)
      validate_month_occurrence(month_occurrence)
    end

    def validate_weeks_attributes
      day_list = schedule[:day_list]
      validate_array(:day_list, day_list, Constants::DAY_LIST)
    end

    # Generalized method for array validation
    def validate_array(field, value, valid_list)
      errors.add(field, code: :datatype_mismatch) and return unless value.is_a?(Array)
      errors.add(field, code: :not_included, list: valid_list) and return unless (value - valid_list).empty?
      true
    end

    def validate_day_list(week_occurrence)
      day_list = schedule[:day_list]
      errors.add(:day_list, code: :invalid_value) and return unless week_occurrence.nil? || Constants::DAY_LIST.include?(day_list)
      true
    end

    def validate_month_occurrence(month_occurrence)
      return true if month_occurrence.zero? || month_occurrence.between?(1, Constants::MAX_DAYS_IN_MONTH)
      errors.add(:month_occurrence, { message: :min_max_exceeded, code: :invalid_value, min_value: 1, max_value: Constants::MAX_DAYS_IN_MONTH })
    end

    def validate_active_channel_presence
      return unless active
      errors.add(:active, message: :active_channel_not_present, code: :active_channel_not_present) unless @item.channels.any? { |ch| !ch['hidden'] }
    end
  end
end
