# frozen_string_literal: true
module BusinessRules
  module Executor
    class ServiceRequestFields
      attr_reader :hidden_req_item_fields, :non_editable_item_fields

      def initialize(entity, user_type)
        @entity = entity
        @user_type = user_type
        @hidden_req_item_fields = {}
        @non_editable_item_fields = {}
      end

      def execute
        req_catalog_items = run_show_hide_rules?(@entity) ? @entity.requested_catalog_items : []
        req_catalog_items.each do |rci|
          scope_begin_rescue do
            br_runner = runner(@entity, @user_type, rci.id)
            @hidden_req_item_fields[rci.id.to_s] = (br_runner.hidden_item_fields.dig(rci.item_id.to_s) || [])
            @non_editable_item_fields[rci.id.to_s] = br_runner.non_editable_fields
          end
        end
      end

      private

      def run_show_hide_rules?(entity)
        ServiceRequest.validate_show_hide(entity)
      end

      def runner(entity, user_type, req_item_id)
        rule_filter = { module_type: :service_request, form_type: :edit_form, user_type: user_type, rule_type: :client_side }
        ServiceRequestShowHide.new(entity, rule_filter, req_item_id)
      end

      def scope_begin_rescue
        yield
      rescue => e
        NewRelic::Agent.notice_error(e, description: "Error while executing Business Rules for AccountID = #{Account.current.id}")
        Rails.logger.error("== Error while executing Business Rules - Exception Trace : #{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")} ==")
      end
    end
  end
end
