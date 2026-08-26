# frozen_string_literal: true

module FileGenerator
  class PdfGeneratorFactory
    def self.get_generator_service(args)
      case args[:entity_type]
      when 'pir'
        return PirPdfGeneratorService.new(args)
      else
        raise ArgumentError, "Unsupported generator type: #{args[:entity_type]}"
      end
    end
  end
end
