# frozen_string_literal: true

module MigrationService
  module TestBed
    class Exporter < InstanceManagement::Core::DataExporter
      def initialize(params)
        super
        @anonmyzer = MigrationService::TestBed::Anonymizer::Core.new
      end

      def store_module_data_local(config_set_item, model_hash, is_remote = false, unique_file_string = nil)
        anonmyized_hash = @anonmyzer.anonmyze(model_hash, config_set_item.module_type)
        super(config_set_item, anonmyized_hash, is_remote, unique_file_string)
      end
    end
  end
end
