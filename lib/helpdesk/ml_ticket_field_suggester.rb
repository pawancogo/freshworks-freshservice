# frozen_string_literal: true

class Helpdesk::MlTicketFieldSuggester
  include PredictiveIntelligence::Freddy
    attr_accessor :options, :ticket
    THRESHOLD = { 'low' => 30, 'med' => 50, 'high' => 80}.deep_freeze #using numbers hypothetically.

    TICKET_FIELDS_FOR_FOREST_PLAN = %w(priority impact urgency)
    TICKET_FIELDS_FOR_PRO_PLAN = %w(group_id category).freeze

    DEFAULT_FIELDS_FOR_PREDICTION = [:priority, :urgency, :impact]

    I18N_TFS_FIELDS = {
    group_id: "ticket_fields.fields.group",
    category: "ticket_fields.fields.category",
    sub_category:"ticket_fields.fields.sub_category",
    item_category:"ticket_fields.fields.item_category",
    urgency: "ticket_fields.fields.urgency",
    priority: "ticket_fields.fields.priority",
    impact: "ticket_fields.fields.impact"
  }.deep_freeze

    def self.enqueue(ticket)
      return if Account.current.mee_tfs_v2_erm? || Account.current.tfs_predict?
      return unless Account.current.tfs_enabled?
      return if ticket.subject.blank? && ticket.description.blank?
      fields = Config.ml_tfs_config[:fields].select { |field| field_sym = field.to_sym; (ticket.send(field_sym).nil? || (DEFAULT_FIELDS_FOR_PREDICTION.include?(field_sym) and ticket.send(field_sym).eql?(TicketConstants::DEFAULT_VALUES_OF_FIELDS[field_sym]))) }
      SidekiqWorker.enqueue(Ml::TicketFieldSuggester::Predict, {ticket_id: ticket.id, fields: fields}) if fields.present?
    end

    def initialize args = {}
      @options = args
    end

    def perform_predict_api
      execute_predict_api
    end

    def perform_feedback_api
        args = {}
        args[:api_type] = :feedback_api
        predicted = @options.delete(:predicted)
        args[:data] = {
                          product_name: MlServiceConfig[:ml_tfs][:product_name],
                          account_id: Account.current.id.to_s,
                          ticket_id: @options[:id].to_s,
                          updated_values: @options.except!(:id, :current_user_id),
                          predicted_values: predicted
                       }
        response_from_api(args)
    end

    def perform_feedback_api_v2
      response_from_api(
        api_type: :feedback_api_v2,
        data: {
                product_name: MlServiceConfig[:ml_tfs][:product_name],
                account_id: Account.current.id.to_s,
                ticket_id: @options[:id].to_s,
                fields: default_feedback_fields,
                custom_fields: custom_feedback_fields
              }
      )
  end

    private

    def default_feedback_fields
      default_fields = @options.slice(*I18N_TFS_FIELDS.keys)
      default_fields.map do |key, value|
        {
          "name" => key,
          "value" => value
        }
      end
    end

    def custom_feedback_fields
      return [] unless Account.current.mee_tfs_custom_fields?
      custom_fields = @options.except(:id, :current_user_id, :predicted).keys - I18N_TFS_FIELDS.keys
      custom_fields.map do |key|
        {
          "name" => key,
          "value" => @options[key]
        }
      end
    end

    def ml_config
      @ml_config ||= Config.ml_tfs_config
    end

    def ticket
      @ticket ||= Account.current.tickets.find(options[:ticket_id])
    end

    def execute_predict_api
      ml_api_response = predict_api_hit
      field_values = JSON.parse(ml_api_response)
      predicted_fields = validate_and_get_predicted_fields(field_values)
      # field_values.each { |key,value| options[:fields].include?(key) && !value["response"].blank? && THRESHOLD[value["conf"]] >= THRESHOLD[threshold] && (predicted_fields[key] = value["response"]) }
      if predicted_fields.present?
        ticket.update(ml_tfs_attributes: { show_predicted: true, fields: predicted_fields})
      end
    end

    def filter_field_according_to_plan(raw_field_values)
      if(!current_account.subscription&.valid_predictive_intelligence_forest_plan?)
        return raw_field_values.slice!(*TICKET_FIELDS_FOR_FOREST_PLAN)
      end
      raw_field_values
    end

    def validate_and_get_predicted_fields(raw_field_values)
      predicted_fields = {}
      suggested_itemcategory_value = nil
      suggested_subcategory_value = nil
      suggested_category_value = nil
      field_for_sugestion = filter_field_according_to_plan(raw_field_values)
      field_for_sugestion.each do |key, value|
          if validate_field_for_prediction?(key , value)
            key_sym = key.to_sym
            response_value = value["response"].to_s.downcase
            if key_sym == :priority
              predicted_fields[key] = TicketConstants::PRIORITY_KEYS_BY_NAME[response_value].to_s if validate_priority_for_prediction?(response_value)
            elsif key_sym == :impact
              predicted_fields[key] = TicketConstants::IMPACT_KEYS_BY_NAME[response_value].to_s if validate_impact_for_prediction?(response_value)
            elsif key_sym == :urgency
              predicted_fields[key] = TicketConstants::URGENCY_KEYS_BY_NAME[response_value].to_s if validate_urgency_for_prediction?(response_value)
            elsif key_sym == :category
              suggested_category_value = value["response"]
            elsif key_sym == :sub_category
              suggested_subcategory_value = value["response"]
            elsif key_sym == :item_category
              suggested_itemcategory_value = value["response"]
            else
              predicted_fields[key] = value["response"]
            end
          end
      end
      # validate category, subcategory and item category values
      if !suggested_category_value.nil? && choices.key?(suggested_category_value)
        predicted_fields["category"] = suggested_category_value
        if !suggested_subcategory_value.nil? && choices[suggested_category_value].key?(suggested_subcategory_value)
          predicted_fields["sub_category"] = suggested_subcategory_value
          if !suggested_itemcategory_value.nil? && choices[suggested_category_value][suggested_subcategory_value].include?(suggested_itemcategory_value)
            predicted_fields["item_category"] = suggested_itemcategory_value
          end
        end
      end

      predicted_fields
    end

    def choices
      @choices ||= current_account.shared_picklist_value_from_cache.each_with_object({}) do |category, category_hash|
        category_hash[category[:value]] = category[:nested_options].each_with_object({}) do |sub_category, sub_category_hash|
          sub_category_hash[sub_category[:value]] = sub_category[:nested_options].map { |item_category| item_category[:value] }
        end
      end
    end

    def current_account
      @current_account ||= Account.current
    end

    def validate_field_for_prediction?(field , value)
      options[:fields].include?(field) && !value["response"].blank? && THRESHOLD[value["conf"]] >= THRESHOLD[ml_config[:threshold]]
    end

    def validate_priority_for_prediction?(response_value)
      TicketConstants::PRIORITY_KEYS_BY_NAME[response_value].present? && !(current_account.features_included?(:priority_matrix) && current_account&.priority_matrix&.enabled?)
    end

    def validate_impact_for_prediction?(response_value)
      TicketConstants::IMPACT_KEYS_BY_NAME[response_value].present? && !(current_account.features_included?(:auto_ticket_impact_switch) && ticket.cmdb_requests.exists?)
    end

    def validate_urgency_for_prediction?(response_value)
      TicketConstants::URGENCY_KEYS_BY_NAME[response_value].present?
    end

  # sample predict response
	#   {
	#     "ticket_type": {
	#         "response": "L1 - How To's",
	#         "conf": 0.71
	#     },
	#     "group_id": {
	#         "response": "245552",
	#         "conf": 0.94
	#     },
	#     "ffs_08": {
	#         "response": "nan",
	#         "conf": 0.82
	#     }
	# }
    def predict_api_hit
      args = {}
      args[:api_type] = :predict_api
      args[:data] = {
                      product_name: MlServiceConfig[:ml_tfs][:product_name],
                      account_id: Account.current.id.to_s,
                      ticket_id:  ticket.id.to_s,
                      subject:  ticket.subject,
                      description:  ticket.description
                    }
      response_from_api(args)
    end

    def response_from_api(args)
      request_url = MlServiceConfig[:ml_tfs][args[:api_type]]
      headers = { "Content-Type" => MlServiceConfig[:ml_tfs][:content_type], 'authorization' => "Bearer #{freddy_jwt_token(Account.current.id)}" }
      # To be removed after QA done
      Rails.logger.info("TFS Feedback Payload: Headers: #{headers} ----- Payload: #{args[:data].to_json} ---- URL: #{request_url}")
      api_client = ServiceHelpers::ServiceClient.new(headers, args[:data].to_json, :post, request_url, :ml_tfs)
      api_client.make_request
    end
end