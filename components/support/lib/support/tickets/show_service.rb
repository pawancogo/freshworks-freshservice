# frozen_string_literal: true

class Support::Tickets::ShowService < Support::ApplicationService
  include BusinessRules::ExecControllerMethods
  include Itil::ApprovalHelperMethods
  include Ticket::ItamLookupFieldsLoader

  def initialize(ticket:, view: :support_show, notes_limit: 3, mobile_request: false, include_ri_attachments: false, approver_visible_fields: false)
    @ticket = ticket
    @view = view
    @notes_limit = notes_limit
    @mobile_request = mobile_request
    @include_ri_attachments = include_ri_attachments
    @executor = sr_br_executor(ticket, :requester)
    @approver_visible_fields = approver_visible_fields
  end

  def call
    ticket_data = {
      ticket: ticket_json,
      ticket_fields: fields_json,
      sections: sections_json,
      workspace_field: workspace_field
    }.merge!(survey_json)
    ticket_data
  end

  private

  def ticket_json
    @ticket.as_blueprint(view: @view, notes_limit: @notes_limit, include_ri_attachments: @include_ri_attachments).merge!(
      requested_catalog_items: requested_catalog_item_details,
      business_rules: { hidden_req_item_fields: @executor.hidden_req_item_fields, non_editable_item_fields: @executor.non_editable_item_fields },
      approver_details: get_approver_details,
      current_context: @ticket.workspace,
      d42_inventory_list: d42_inventory_list
    )
  end

  def d42_inventory_list
    cmdb_requests = if @ticket.loaner_service_request?
                      @ticket.get_requested_loaner_item&.device42_cmdb_requests || []
                    else
                      @ticket.device42_cmdb_requests
                    end
    (cmdb_requests || []).map { |req| { id: req.item_id, item_type: req.item_type } }
  end

  def fields_json
    # changed below because rendering via already scoped is not getting unscoped when ws changes
    Ticket::TicketFieldBlueprint.render_as_json(customer_visible_fields, view: @view, ticket: @ticket, current_context: @ticket.workspace)
  end

  def sections_json
    sections = current_account.ticket_sections.includes(:section_fields, :section_picklist_mappings)
    Support::Utils::TicketFields.section_data_hash(sections, current_account)
  end

  # Survey Methods - START
  def survey_json
    return csat_survey_data if current_account.csat_survey_serv?
    return {} unless survey_required?
    survey_data
  end

  def csat_survey_data
    return {} unless @ticket.requester_id == User.current.id
    survey_trigger_info = @ticket.survey_trigger_info
    return csat_response_data if can_view_csat_survey?(survey_trigger_info)
    survey_trigger_id = survey_trigger_info.dig(:survey_trigger_id)
    return {} unless survey_trigger_id
    survey_trigger = current_account.survey_triggers.find_by(id: survey_trigger_id)
    return {} unless valid_survey_trigger?(survey_trigger, survey_trigger_info)
    portal_collector = survey_trigger.portal_collector
    return {} unless portal_collector && portal_collector['id'].eql?(survey_trigger_info.dig(:portal_collector_id))
    return {
      ss_survey: {
        survey_id: survey_trigger.survey_id,
        survey_collector_id: portal_collector['id'],
        portal_content: portal_collector['portal_content'],
        button_placeholder_content: portal_collector['button_placeholder_content'],
        cdn_domain: Csat::SURVEY_SERV_CONFIG[:cdn_domain],
        survey_iframe_orgin_url: Csat::SURVEY_SERV_CONFIG[:iframe_origin_url],
        transaction_id: survey_trigger_info.dig(:transaction_id),
        region: CommonConstants::POD_REGION_MAPPINGS[PodConfig['CURRENT_REGION']]
      }
    }
  end

  def valid_survey_trigger?(survey_trigger, survey_trigger_info)
    survey_trigger && survey_trigger.active? && survey_trigger.survey_id.eql?(survey_trigger_info.dig(:survey_id)) && survey_trigger.survey_info['state'].eql?(::Csat::Constants::ACTIVE)
  end

  def csat_response_data
    return { ss_survey: { ss_old_survey_result: true } }.merge(@csat_survey_result) if defined?(@csat_survey_result) && @csat_survey_result.present?
    {
      ss_survey: {
        survey_result_id: @csat_ss_survey_result.id,
        cdn_domain: Csat::SURVEY_SERV_CONFIG[:cdn_domain],
        survey_iframe_orgin_url: Csat::SURVEY_SERV_CONFIG[:iframe_origin_url]
      }
    }
  end

  def can_view_csat_survey?(survey_trigger_info)
    if survey_trigger_info.dig(:requester_responded).blank?
      return if survey_trigger_info.present?
      survey_result = @ticket.survey_results.recent_response_for_user(User.current.id).first
      return unless survey_required? && survey_result
      set_csat_survey_result(survey_result)
    else
      survey_result = @ticket.survey_results.recent_response_for_user(User.current.id).first
      set_csat_survey_result(survey_result) if survey_result
    end
  end

  def set_csat_survey_result(survey_result)
    if survey_result.ss_response_id
      @csat_ss_survey_result = survey_result
    else
      @csat_survey_result = survey_data(match_survey: false)
    end
  end

  def survey_required?
    Account.current.features_included?(:surveys) && (@ticket.closed? || @ticket.resolved?) && !@ticket.is_merged_ticket
  end

  # support_v2
  # when no survey is active and ticket has rating, return rating
  def survey_data(match_survey: true)
    result = {}
    if can_view_survey?
        result[:survey] = SurveyBlueprint.render_as_json(current_survey, view: :private_v4_show_support_view)
        result[:survey_meta] = {csat_v4: true}
        recent_sent_result = @ticket.survey_results.last
        matching_survey = fetch_matching_survey(recent_sent_result) if match_survey
        if matching_survey
          @rule_response = matching_survey.survey_rule_response
          result[:matching_survey] = SurveyBlueprint.render_as_json(matching_survey, view: :private_v4_show_support_view)
          result[:rules] = @rule_response
        end
    end
    result[:survey_rating] = survey_rating_data if survey_result && !survey_result.ss_response_id
    result
  end

  def fetch_matching_survey(recent_sent_result)
    (recent_sent_result&.not_rated? && !recent_sent_result.ss_response_id) ? recent_sent_result.survey : Survey.matching_survey(@ticket, Survey::PLACE_HOLDER)
  end

  def survey_rating_data
    result = survey_result.as_blueprint
    result['response_data'] = SurveyHelper.stitched_response_data(survey_result)
    result
  end

  def can_view_survey?
    current_survey and (@ticket.requester_id == User.current.id)
  end

  def current_survey
      survey_result
      if @_result && !@_result.ss_response_id
        @_current_survey ||= @_result.survey
      else
        @_recent_sent_result ||= @ticket.survey_results.last
        @_current_survey ||= fetch_matching_survey(@_recent_sent_result)
      end
  end

  def survey_result
    @_result ||= @ticket.survey_results.recently_rated.first
  end

  def customer_visible_fields
    @_customer_visible_fields ||= begin
      current_portal.optimised_ticket_fields_scoper(workspace: @ticket.workspace).customer_visible
    end
  end
  
  def get_approver_details
    return if @ticket.incident? || (!Account.current.approvals_writes_to_service? && @ticket.approvals.blank?)
    get_approver_details_v2(@ticket)
  end

  # TODO: Move to Blueprint
  def requested_catalog_item_details
    current_account.requested_catalog_items.exclude_archived_ws({ join_table: :item, association_name: 'catalog_items' }).includes(preload_associations)
        .where(service_request_id: @ticket.related_ticket_ids).each_with_object([]) do |req_item, arr|
      load_requested_item_itam_lookup_fields_values(req_item)
          arr << {
              stage: req_item.stage_name,
              id: req_item.id,
              item_id: req_item.item_id,
              display_id: req_item.item.display_id,
              service_request_id: req_item.service_request_id,
              name: translate_value(req_item.item, 'name'),
              description: translate_value(req_item.item, 'description'),
              short_description: translate_value(req_item.item, 'short_description'),
              is_quantity_visible: req_item.item.is_quantity_visible?,
              quantity: (req_item.item.is_quantity_visible? ? req_item.quantity : nil),
              is_cost_visible: req_item.item.is_cost_visible?,
              cost: (req_item.item.is_cost_visible? ? req_item.requested_item_cost : nil),
              is_delivery_time_visibility: req_item.item.is_delivery_time_visible?,
              delivery_time: req_item.item.delivery_time,
              loaned: req_item.loaned?,
              from_date: req_item.from_date,
              to_date: req_item.to_date,
              location: req_item.location.try(:name),
              remarks: req_item.remarks,
              attachment_mandatory: req_item.item.attachment_mandatory,
              fields: req_item.items_field_details(translate: !@mobile_request, approver_visible_fields: @approver_visible_fields),
              active: !ri_ticket_completed?(req_item),
              attachments: Helpdesk::AttachmentBlueprint.render_as_json(req_item.default_attachments, view: :support),
              cloud_files: Helpdesk::CloudFileBlueprint.render_as_json(req_item.cloud_files, view: :private_api)
          }
    end
  end

  def ri_ticket_completed?(req_item)
    @ticket.completed? || (req_item.service_request || req_item.archived_service_request).completed?
  end

  def preload_associations
    associations = [{item: :portal_visible_fields}, :lookup_field_value, :location, :requested_item_value]
    associations.push(:service_request, :archived_service_request) if current_account.ticket_archival? && @ticket.archive_ticket?
    associations
  end

  def workspace_field
    ::Ticket::TicketFieldBlueprint.render_as_json(Account.current.ticket_fields.find_by(field_type: 'default_workspace'), {view: :support_new, ticket: @ticket})
  end

  def translate_value(item, property_name)
    @mobile_request ? item.send(property_name) : item.send("translated_#{property_name}")
  end
end
