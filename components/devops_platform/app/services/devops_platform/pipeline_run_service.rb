# frozen_string_literal: true
module DevopsPlatform
  class PipelineRunService < ApplicationService
    attr_reader :pipeline_run_action, :change_id, :pipeline_run_args

    def initialize(action, change_id, args)
      @pipeline_run_action = action
      @change_id = change_id
      @pipeline_run_args = args
    end

    def call
      Constants::ACTION_CLASS_BY_NAME[pipeline_run_action].call(pipeline_run_payload)
    end

    private

    def pipeline_run_payload
      send("#{pipeline_run_action}_pipeline_run_payload")
    end

    def associate_pipeline_run_payload
      {
        application_type: pipeline_run_args[:application_type],
        connection_id: pipeline_run_args[:connection_id].to_i,
        associate_urls: [pipeline_run_args[:pipeline_run_url]],
        associate_entity_type: pipeline_run_args[:entity_type],
        entity_id: change_id,
        application_config: pipeline_run_args[:application_config]
      }
    end

    def disassociate_pipeline_run_payload
      {
        disassociate_entity_type: pipeline_run_args[:entity_type],
        disassociate_ids: pipeline_run_args[:disassociate_ids],
        entity_id: change_id,
        entity: pipeline_run_args[:entity]
      }
    end

    def index_pipeline_run_payload
      {
        action: pipeline_run_action,
        type: pipeline_run_args[:entity_type],
        entity_id: change_id.to_i,
        page: pipeline_run_args[:page],
        per_page: pipeline_run_args[:per_page]
      }
    end
  end
end
