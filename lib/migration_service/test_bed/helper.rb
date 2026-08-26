# frozen_string_literal: true

module MigrationService
  module TestBed
    module Helper
      def shift_alpha(str)
        return str if str.blank?
        str.each_char.map do |ch|
          if ch.match?(/[a-z]/)
            ((ch.ord - 'a'.ord + 1) % 26 + 'a'.ord).chr
          elsif ch.match?(/[A-Z]/)
            ((ch.ord - 'A'.ord + 1) % 26 + 'A'.ord).chr
          else
            ch
          end
        end.join
      end
    end
  end
end
