# frozen_string_literal: true

require_relative '../construct_helper'

module Payloads
  module Csat
    module PayloadHelper
      include Payloads::ConstructHelper

      def survey_deleted
        return @survey_deleted if defined?(@survey_deleted)
        @survey_deleted = construct_payload('spec/helpers/payloads/csat/survey_deleted_payload.json')
      end

      def survey_state_change
        return @survey_state_change if defined?(@survey_state_change)
        @survey_state_change = construct_payload('spec/helpers/payloads/csat/survey_state_change_payload.json')
      end

      def survey_updated
        return @survey_updated if defined?(@survey_updated)
        @survey_updated = construct_payload('spec/helpers/payloads/csat/survey_updated_payload.json')
      end

      def response_updated
        return @response_updated if defined?(@response_updated)
        @response_updated = construct_payload('spec/helpers/payloads/csat/response_updated_payload.json')
      end

      def survey_created
        return @survey_created if defined?(@survey_created)
        @survey_created = construct_payload('spec/helpers/payloads/csat/survey_created_payload.json')
      end

      def survey_language_disable
        @survey_language_disable ||= construct_payload('spec/helpers/payloads/csat/survey_language_disable_payload.json')
      end

      def survey_language_enable
        @survey_language_enable ||= construct_payload('spec/helpers/payloads/csat/survey_language_enable_payload.json')
      end

      def survey_language_remove
        @survey_language_remove ||= construct_payload('spec/helpers/payloads/csat/survey_language_remove_payload.json')
      end

      def survey_language_add
        @survey_language_add ||= construct_payload('spec/helpers/payloads/csat/survey_language_add_payload.json')
      end

      def teams_trigger
        @teams_trigger ||= construct_payload('spec/helpers/payloads/csat/teams_trigger_payload.json')
      end

      def slack_trigger
        @slack_trigger ||= construct_payload('spec/helpers/payloads/csat/slack_trigger_payload.json')
      end
    end
  end
end
