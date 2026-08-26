# frozen_string_literal: true

class Result
  attr_reader :value, :errors

  def self.success(value = nil)
    new(success: true, value: )
  end

  def self.failure(errors = [])
    new(success: false, errors: )
  end

  # convenience API when only one error is present
  def self.error(code = nil)
    new(success: false, errors: [Result::Error.new(code:)])
  end

  def success?
    @success
  end

  def failure?
    !@success
  end

  def api_errors
    { errors: errors.map(&:as_json) }
  end

  private

  def initialize(success:, value: nil, errors: [])
    @success = success
    @value = value
    @errors = errors
  end
end
