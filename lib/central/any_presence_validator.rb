# frozen_string_literal: true

module Central
  class AnyPresenceValidator < ActiveModel::Validator
    def validate(record)
      return if options[:fields].any? { |attr| record.send(attr).present? }
      record.errors.add(:base, "one of [#{options[:fields].join(', ')}] should be present")
    end
  end
end
