# frozen_string_literal: true

# Risk categories: 1=Low, 2=Medium, 3=High, 4=Very High (fixed order).
# Fixed: Low starts at 0, Very High ends at 100. Ranges must be continuous and non-overlapping.
class RiskThresholdValidation < ApiValidation
  REQUIRED_KEYS = { 1 => 'Low', 2 => 'Medium', 3 => 'High', 4 => 'Very High' }.freeze
  RISK_SCORE_MIN = 0
  RISK_SCORE_MAX = 100
  EXPECTED_BOUNDARY_POINTS = 8
  KEYS_DESCRIPTION = REQUIRED_KEYS.map { |k, v| "#{k}=#{v}" }.join(', ').freeze

  attr_accessor :change_risk_mapping

  validate :validate_risk_threshold_rules

  def self.keys_description
    KEYS_DESCRIPTION
  end

  def initialize(request_params, _item = nil, _allow_string_param = false)
    self.skip_hash_params_for_parameters = [:change_risk_mapping]
    @change_risk_mapping = request_params[:change_risk_mapping]
    super(request_params, nil, false)
  end

  private

  def validate_risk_threshold_rules
    return add_error('is required', 'missing_field') if change_risk_mapping.blank?
    return add_error('must be a hash', 'invalid_value') unless change_risk_mapping.is_a?(Hash)
    return unless validate_key_presence

    ranges = build_ranges
    return if ranges.nil?

    validate_fixed_boundaries(ranges)
    validate_continuous_ranges(ranges)
    validate_boundary_points(ranges)
  end

  def validate_key_presence
    malformed_keys = change_risk_mapping.keys.reject { |k| integer_like?(k) }
    if malformed_keys.any?
      add_error("keys must be integers. Invalid: #{malformed_keys.join(', ')} (#{self.class.keys_description})", 'invalid_value')
      return false
    end

    missing_keys = REQUIRED_KEYS.keys - change_risk_mapping.keys.map(&:to_i)
    if missing_keys.any?
      add_error("missing required keys: #{missing_keys.join(', ')} (#{self.class.keys_description})", 'invalid_value')
      return false
    end

    true
  end

  def add_error(message, code = 'invalid_value')
    errors.add(:change_risk_mapping, message, code: code)
  end

  def build_ranges
    ranges = {}
    failure = change_risk_mapping.find do |key, value|
      risk_level = key.to_i
      unless REQUIRED_KEYS.key?(risk_level)
        add_error("invalid key: #{key}. Must be #{self.class.keys_description}", 'invalid_value')
        next true
      end

      range = parse_range(key, value)
      next true unless range

      ranges[risk_level] = range
      false
    end
    ranges unless failure
  end

  def parse_range(key, value)
    unless value.is_a?(Array) && value.length == 2
      add_error("value for key #{key} must be an array of 2 integers [start, end]")
      return nil
    end
    unless integer_like?(value[0]) && integer_like?(value[1])
      add_error("values for key #{key} must be integers")
      return nil
    end
    start_val = value[0].to_i
    end_val = value[1].to_i
    if start_val < RISK_SCORE_MIN || start_val > RISK_SCORE_MAX ||
        end_val < RISK_SCORE_MIN || end_val > RISK_SCORE_MAX
      add_error("values for key #{key} must be within #{RISK_SCORE_MIN}-#{RISK_SCORE_MAX}")
      return nil
    end
    if start_val >= end_val
      add_error("empty or invalid range for key #{key}: start must be less than end")
      return nil
    end
    [start_val, end_val]
  end

  def integer_like?(val)
    return false if val.is_a?(Float)

    val.is_a?(Integer) || val.to_s.match?(/\A-?\d+\z/)
  end

  def validate_fixed_boundaries(ranges)
    add_error("#{REQUIRED_KEYS[1]} must start at #{RISK_SCORE_MIN}") if ranges[1][0] != RISK_SCORE_MIN
    add_error("#{REQUIRED_KEYS[4]} must end at #{RISK_SCORE_MAX}") if ranges[4][1] != RISK_SCORE_MAX
  end

  def validate_continuous_ranges(ranges)
    REQUIRED_KEYS.keys.each_cons(2) do |prev_key, curr_key|
      expected_start = ranges[prev_key][1] + 1
      next if ranges[curr_key][0] == expected_start

      add_error("#{REQUIRED_KEYS[curr_key]} must start at #{REQUIRED_KEYS[prev_key]} end + 1 (ranges must be continuous)")
    end
  end

  def validate_boundary_points(ranges)
    boundary_points = ranges.values.flatten.uniq.sort
    add_error('end points must be in ascending order with no repeated values') if boundary_points.size != EXPECTED_BOUNDARY_POINTS
    add_error("boundaries must span #{RISK_SCORE_MIN} to #{RISK_SCORE_MAX}") if boundary_points.first != RISK_SCORE_MIN || boundary_points.last != RISK_SCORE_MAX
  end
end
