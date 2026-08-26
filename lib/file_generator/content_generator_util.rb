# frozen_string_literal: true

module FileGenerator
  class ContentGeneratorUtil
    def initialize(args)
      @args = args
    end

    def generate_content
      begin
        generator_service = fetch_generator_service
        generator_service.call
      rescue => e
        Rails.logger.error "Error while generating content for account: #{Account.current.id}, args: #{args}, #{e.message}"
      end
    end

    attr_reader :args

    private

    def fetch_generator_service
      # fetch generator based on format type
      generator_factory = case args[:format]
        when 'pdf'
          PdfGeneratorFactory
        else
          ContentGeneratorFactory # Can be used for other file conversions like docx,.
      end
      generator_factory.get_generator_service(args)
    end
  end
end
