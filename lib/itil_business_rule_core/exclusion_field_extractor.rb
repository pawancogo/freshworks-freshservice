# frozen_string_literal: true

module ItilBusinessRuleCore
  class ExclusionFieldExtractor
    class << self
      def extract(token)
        return [] if token.blank?

        exclude_field_hash = JWT.decode(token, '', false, { algorithm: 'HS256' })[0] rescue {}
        return [] if exclude_field_hash.blank?

        (exclude_field_hash || {}).values.map { |field| JSON.parse(field) rescue [] }.flatten
      end
    end
  end
end
