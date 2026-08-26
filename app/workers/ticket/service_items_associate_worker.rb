# frozen_string_literal: true

module Ticket
  class ServiceItemsAssociateWorker < BaseWorker
    include ::Journeys::RequestAssociationConcern
    include FormatDates
    include Catalog::MandatoryFieldValidator

    sidekiq_options queue: :relatedtickets, retry: 3, backtrace: 10

    def perform(args)
      @ticket = find_ticket(args[:ticket_id])
      @catalog_items = catalog_scoper.index_by(&:display_id)
      @items = args[:items] || []
      @source_entity_id = args[:source_entity_id]
      @flexible_mode = Account.current.esm_default_service_items? && args[:flexible_mode]

      # Associate service items first if present
      missing_mandatory = collect_missing_mandatory_fields if flexible_mode?
      associate_items_to_ticket if should_associate_service_items?
      add_note(missing_mandatory) if missing_mandatory.present?
      # Associate request if present
      associate_request(@ticket, @source_entity_id) if should_associate_request?(@ticket, @source_entity_id)
      Rails.logger.info('Associated all catalog items')
    rescue => e
      handle_error(e)
    end

    private

    def find_ticket(ticket_id)
      scoper.find_by(id: ticket_id)
    end

    def associate_items_to_ticket
      @items.each do |item|
        catalog_item = @catalog_items[item['id']]
        next unless catalog_item
        req_item = build_requested_item(catalog_item, item)
        assign_custom_fields(req_item, item['custom_fields'])
        Rails.logger.info("Associated catalog item: #{catalog_item.display_id} with ticket id: #{@ticket.id}")
      end
      @ticket.save_ticket!
    end

    def build_requested_item(catalog_item, item)
      Rails.logger.info("Associating catalog item: #{catalog_item.display_id} with ticket id: #{@ticket.id}")
      req_item = @ticket.requested_catalog_items.build(selected: true, item: catalog_item)
      req_item.quantity = item['quantity'].presence || req_item.quantity
      req_item
    end

    def assign_custom_fields(req_item, custom_fields)
      req_item_value = req_item.build_requested_item_value
      req_item_value.skip_tz_conv = true
      attrs = enrich_requested_item_value_attributes(req_item.item, custom_fields)
      req_item.requested_item_value_attributes = attrs
    end

    # Matches Ticket::RequestItemsController#build_requested_item_obj and
    # Support::V2::Catalog::ItemsController#handle_formula_fields so formula fields
    # persist to catalog_requested_item_additional_value_exts.formulas.
    def enrich_requested_item_value_attributes(catalog_item, custom_fields)
      return {} if custom_fields.blank?

      attrs =
        if custom_fields.is_a?(ActionController::Parameters)
          custom_fields.permit!.to_h.stringify_keys
        else
          custom_fields.to_h.stringify_keys
        end

      combine_date_time_params_for_formula(attrs)
      multi_select_field_names = catalog_item.multi_select_fields_for_api.keys.to_set
      attrs.each do |field_name, value|
        next if multi_select_field_names.include?(field_name)

        field_attrs = { field_name => value }
        ParamsHelper.convert_values_to_ids(catalog_item, field_attrs)
        attrs[field_name] = field_attrs[field_name]
      end

      adapter = FormService::Formula::Adapters::CatalogItemAdapter.new(catalog_item)
      FormService::Formula::FieldHandler.call(adapter: adapter, attributes: attrs)

      attrs
    end

    def flexible_mode?
      @flexible_mode == true
    end

    def collect_missing_mandatory_fields
      return {} if @items.blank?

      missing_by_item = {}
      @items.each do |item|
        catalog_item = @catalog_items[item['id']]
        next unless catalog_item

        custom_fields = item['custom_fields'] || {}
        missing = missing_mandatory_fields(catalog_item, custom_fields)
        next if missing.blank?

        missing_by_item[item['id']] = { catalog_item: catalog_item, fields: missing }
      end
      missing_by_item
    end

    def add_note(missing_by_item)
      feedback = build_mandatory_fields_missing_feedback(missing_by_item)
      return if feedback.blank?

      plain_feedback = Nokogiri::HTML(feedback).text
      note = @ticket.notes.build(
        user_id: Account.current.system_user_from_cache.id,
        note_body_attributes: { body: plain_feedback, body_html: feedback },
        source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
        private: true
      )
      note.account_id = Account.current.id
      note.save_note
    end

    def build_mandatory_fields_missing_feedback(missing_by_item)
      lines = []
      lines << "<p>#{I18n.t('journey_activities.flexible_mode_note_header')}</p>"
      lines << '<ul>'
      missing_by_item.each do |_item_id, data|
        catalog_item = data[:catalog_item]
        field_labels = data[:fields].map { |field| "\"#{ERB::Util.html_escape(field.label)}\"" }.join(', ')
        item_name = ERB::Util.html_escape(catalog_item.name)
        lines << "<li>#{I18n.t('journey_activities.flexible_mode_note_item', item_name: item_name, field_labels: field_labels, service_item: I18n.t('service_item'))}</li>"
      end
      lines << '</ul>'
      lines << "<p>#{I18n.t('journey_activities.flexible_mode_note_footer', service_request: I18n.t('service_request'))}</p>"
      lines.join
    end

    def handle_error(exception)
      NewRelic::Agent.notice_error(exception)
      Rails.logger.error("Error while associating service catalog items to ticket id: #{@ticket.id} Exception: #{exception.class} Message: #{exception.message}")
      raise exception
    end

    def scoper
      Account.current.tickets
    end

    def catalog_scoper
      Account.current.catalog_items.active.visible
    end

    def should_associate_service_items?
      Rails.logger.info('No service_items provided, skipping association') if @items.blank?
      @items.present? && Account.current.service_catalog_enabled?
    end
  end
end
