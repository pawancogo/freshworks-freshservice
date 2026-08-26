# frozen_string_literal: true
class MockActiveModelErrors
  def initialize
    @errors = Hash.new { |hash, key| hash[key] = [] }
  end

  def add(attribute, message)
    @errors[attribute] << message
  end

  def [](attribute)
    @errors[attribute]
  end

  def full_messages
    @errors.flat_map do |attribute, messages|
      messages.map { |msg| "#{self.class.humanize(attribute.to_s)} #{msg}" }
    end
  end

  def empty?
    @errors.empty?
  end

  def self.humanize(string)
    string.tr(/_/, ' ').capitalize
  end
end
