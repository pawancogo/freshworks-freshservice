# frozen_string_literal: true

module XlaScore
  class XlaScoreLevelValidation
    include ActiveModel::Validations

    attr_accessor :xla_score_levels

    validate :validate_levels_present
    validate :validate_level_keys, if: -> { errors.blank? }
    validate :validate_ranges_and_coverage, if: -> { errors.blank? }

    def initialize(params)
      self.xla_score_levels = params[:xla_score_levels]
    end

    private

    def validate_levels_present
      if xla_score_levels.blank?
        errors.add(:xla_score_levels, 'Band configuration must be provided')
        return
      end

      return if xla_score_levels.size == ::XlaScore::SCORE_LEVEL_ENUM.size

      errors.add(:xla_score_levels, "must contain exactly #{::XlaScore::SCORE_LEVEL_ENUM.size} levels")
    end

    def validate_level_keys
      return if xla_score_levels.keys.map(&:to_sym) == ::XlaScore::SCORE_LEVEL_ENUM.keys

      errors.add(:xla_score_levels, 'must contain poor, average, good, excellent in exact order')
    end

    # Validates numeric ranges, overlap, and contiguous 0-100 coverage in a single pass.
    # Iterates bands in order (poor, average, good, excellent), checking each band's
    # bounds are valid integers in 0-100 with lower < upper, and that each band
    # starts at previous band's upper_bound + 1 (no overlaps or gaps).
    def validate_ranges_and_coverage
      prev_upper = nil

      xla_score_levels.each_value do |band|
        error = validate_band(band, prev_upper)
        if error
          errors.add(:xla_score_levels, error)
          return
        end
        prev_upper = band[:upper_bound]
      end

      return if prev_upper == 100

      errors.add(:xla_score_levels, 'Score range must cover 0-100 without gaps.')
    end

    def validate_band(band, prev_upper)
      lower = band[:lower_bound]
      upper = band[:upper_bound]

      return 'Please enter valid numeric ranges for each band.' unless valid_bounds?(lower, upper)
      return 'Score range must cover 0-100 without gaps.' if prev_upper.nil? && !lower.zero?
      return 'Score ranges cannot overlap between bands.' if prev_upper && lower <= prev_upper
      return 'Score range must cover 0-100 without gaps.' if prev_upper && lower != prev_upper + 1
    end

    def valid_bounds?(lower, upper)
      lower.is_a?(Integer) && upper.is_a?(Integer) && lower >= 0 && upper <= 100 && lower < upper
    end
  end
end
