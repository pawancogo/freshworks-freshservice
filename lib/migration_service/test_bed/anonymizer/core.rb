# frozen_string_literal: true

module MigrationService
  module TestBed
    module Anonymizer
      class Core
        include MigrationService::TestBed::Anonymizer::Constants

        def initialize
          @anonmyized_mapper = {}
          @custom_anonmyzers = {
            workflow: MigrationService::TestBed::Anonymizer::Workflow.new,
            agent: MigrationService::TestBed::Anonymizer::Agent.new,
            user: MigrationService::TestBed::Anonymizer::User.new,
            credentials: MigrationService::TestBed::Anonymizer::Credential.new,
            catalog_item: MigrationService::TestBed::Anonymizer::CatalogItem.new,
            business_object: MigrationService::TestBed::Anonymizer::BusinessObject.new
          }
        end

        def anonmyze(data, module_type)
          return data if ANONYMISATION_DETAILS[module_type].blank?

          if ANONYMISATION_DETAILS[module_type][:custom_class].present?
            anonmyzer = @custom_anonmyzers[ANONYMISATION_DETAILS[module_type][:custom_class]]
            data = anonmyzer.anonmyze(data)
          else
            ANONYMISATION_DETAILS[module_type][:columns].each do |details|
              data_type = details[:data_type]

              data[details[:column_name]] = case
              when data_type.eql?(:text)
                Faker::Lorem.words.join("_")
              when data_type.eql?(:number)
                Faker::Number.number(digits: 5)
              end
            end
          end

          data
        end
      end
    end
  end
end
