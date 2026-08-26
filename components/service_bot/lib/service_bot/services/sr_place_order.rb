# frozen_string_literal: true

module ServiceBot
  module Services
    class SrPlaceOrder
      include Bot::ItemMethods
      include FormatDates

      attr_reader :params, :service_request, :errors, :validator

      # IMPORTANT:: This is service is not supported for catalog items which have
      # 1. Loaner Items
      # 2. Bundle Items
      # 3. Lookup Fields
      # 4. Dependent Fields
      # 5. Dynamic Sections
      # Example params::
      # payload = { requester_email: 'sample@domain.com', quantity: 2, cf_txt_3: 'assdas', cf_url_3: 'htt://www.dasd.com' }
      # cf_txt_3, cf_url_3 - custom form fields
      def initialize(item: , payload: , channel: :ms_teams, freddy_feedback: {})
        @item = item
        @channel = channel
        @freddy_feedback = freddy_feedback.merge(event_source: ServiceBot::EVENT_SOURCE[@channel])
        @validator = ServiceBot::Validators::SrPlaceOrderValidation.new(params: payload, item: @item, freddy_feedback: @freddy_feedback)
      end

      def ticket
        @service_request
      end

      def execute
        @params = @validator.construct_form_params
        merge_formula_field_values_into_params! if current_account.itsm_sr_new_fields? && current_account.features_included?(:formula_attachment_fields) && current_account.support_v2?
        order_placed
      rescue => e
        Rails.logger.error("Error while service item place order #{e.message} for account_id #{current_account.id} and display_id #{@item.display_id}")
        false
      end

      def valid?
        validator.valid?
      end

      def all_errors
        return validator.errors if validator.errors.present?
        service_request.errors
      end

      def current_account
        Account.current
      end

      def current_user
        @requester ||= (User.get_user_with_email(@validator.requester_email) || User.current)
      end

      def construct_ticket_hash
        ticket_hash = super
        ticket_hash[:source] = TicketConstants::SOURCE_KEYS_BY_TOKEN[@channel]
        ticket_hash
      end

      private

      # Merge formula values into attributes before persist (see Ticket::RequestItemsController;
      # Support::V2::Catalog::ItemsController#handle_formula_fields; ServiceItemsAssociateWorker#enrich_requested_item_value_attributes).
      # Retry flags on the item bucket are for the Freddy/service-bot path only.
      def merge_formula_field_values_into_params!
        return if @params.blank?

        requested_item_values = @params[:requested_item_values]
        return if requested_item_values.blank?

        item_bucket = requested_item_values[@item.display_id.to_s]
        return if item_bucket.blank?

        attributes = item_bucket[:requested_item_value_attributes] || item_bucket['requested_item_value_attributes'] || {}
        return unless attributes.is_a?(Hash)

        attrs = attributes.to_h.with_indifferent_access
        combine_date_time_params_for_formula(attrs)
        item_bucket[:requested_item_value_attributes] = attrs

        handler = FormService::Formula::FieldHandler.call(
          adapter: FormService::Formula::Adapters::CatalogItemAdapter.new(@item),
          attributes: attrs
        )
        apply_formula_sync_retry_flags_to_item_bucket(item_bucket, handler)
      end

      # NFR: when Evalserv bulk-evaluate is rate-limited, persist retry hints on the same
      # requested_item_values entry so Helpdesk::Ticket#build_requested_catalog_items can
      # assign them to Catalog::RequestedItem (see Ticket::RequestItemsController#build_requested_item_obj).
      def apply_formula_sync_retry_flags_to_item_bucket(item_bucket, handler)
        return if handler.blank?
        return unless handler.retry_formula_sync_after_commit?

        item_bucket[:retry_formula_sync_after_commit] = true
        item_bucket[:formula_sync_retry_after_seconds] = handler.retry_after_seconds
      end
    end
  end
end
