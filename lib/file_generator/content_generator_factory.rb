# frozen_string_literal: true

module FileGenerator
  class ContentGeneratorFactory
    def self.get_generator_service(args)
      case args[:entity_type]
      when 'pir'
        return PirContentGeneratorService.new(args)
      when 'pir_template'
        return PirTemplateGeneratorService.new(args)
      else
        raise ArgumentError, "Unsupported generator type: #{args[:entity_type]}"
      end
    end
  end
end
