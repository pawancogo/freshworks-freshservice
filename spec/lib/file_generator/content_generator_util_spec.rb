# frozen_string_literal: true

require 'rails_helper'
require 'file_generator/content_generator_util'

RSpec.describe FileGenerator::ContentGeneratorUtil do
  let(:args) { { format: 'pdf' } }
  let(:generator_util) { FileGenerator::ContentGeneratorUtil.new(args) }

  describe '#generate_content' do
    it 'calls the appropriate generator service' do
      generator_service = double('generator_service')
      allow(generator_service).to receive(:call)
      allow(generator_util).to receive(:fetch_generator_service).and_return(generator_service)
      generator_util.generate_content
      expect(generator_service).to have_received(:call)
    end

    it 'handles errors gracefully' do
      allow(generator_util).to receive(:fetch_generator_service).and_raise('Error while generating content')
      expect(Rails.logger).to receive(:error).with(/Error while generating content for account/)
      generator_util.generate_content
    end
  end

  describe '#fetch_generator_service' do
    context 'when format is pdf' do
      it 'returns PirPdfGeneratorService' do
        generator_util.instance_variable_set(:@args, { format: 'pdf', entity_type: 'pir' })
        service = generator_util.send(:fetch_generator_service)
        expect(service).to be_an_instance_of FileGenerator::PirPdfGeneratorService
      end
    end

    context 'when format is docx' do
      it 'returns PirContentGeneratorService' do
        generator_util.instance_variable_set(:@args, { format: 'docx', entity_type: 'pir' })
        service = generator_util.send(:fetch_generator_service)
        expect(service).to be_an_instance_of FileGenerator::PirContentGeneratorService
      end
    end
  end

  context 'when an exception is raised during generate_content' do
    it 'logs the error' do
      allow(generator_util).to receive(:fetch_generator_service).and_raise('Error while generating content')
      expect(Rails.logger).to receive(:error).with(/Error while generating content for account/)
      generator_util.generate_content
    end
  end
end
