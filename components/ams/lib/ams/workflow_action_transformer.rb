# frozen_string_literal: true

module Ams
  module WorkflowActionTransformer
    include Enrichment::ActivityServices::Helper

    # Generate ticket activities using the existing enrichment helper
    def parse_alert_automator_system_changes(ticket, wf_changes)
      parsed_changes = transform(wf_changes)
      parse_system_changes({}, ticket, parsed_changes, Va::Config::ALERT_WORKFLOW)
    end

    private

    # Fields in which the values should be in array format
    VALUE_ARRAY_FIELDS = %w[add_note].freeze
    # Fields present in the legacy workflow actions
    WF_ACTION_ALLOWED_FIELDS = %i[name private].freeze
    private_constant :VALUE_ARRAY_FIELDS, :WF_ACTION_ALLOWED_FIELDS

    # Transform the below given payload into list of legacy workflow actions
    # [
    #   {
    #     "name": "state",
    #     "values": ["2"]
    #   },
    #   {
    #     "name": "priority",
    #     "values": ["1"]
    #   },
    #   {
    #     "name": "add_note",
    #     "dynamicBodyHtml": "cpu",
    #     "values": [],
    #     "private" : true
    #   },
    #   {
    #     "name": "add_tag",
    #     "values": "volume"
    #   },
    #   {
    #     "name": "department",
    #     "values": ["1"]
    #   }
    # ]
    # Output:
    # [
    #   {
    #     "name": "state",
    #     "value": "2"
    #   },
    #   {
    #     "name: "priority",
    #     "value": "1"
    #   },
    # ]
    def transform(wf_changes)
      wf_changes.map do |wf_obj|
        value = get_value(wf_obj)
        next if value.nil?

        wf_obj.slice(*WF_ACTION_ALLOWED_FIELDS).tap do |hsh|
          hsh[:value] = value
        end
      end.compact
    end

    # This is method is used for fetching the
    # value either as an array or a single value
    # based on the field type
    def get_value(wf_obj)
      if VALUE_ARRAY_FIELDS.include?(wf_obj[:name])
        wf_obj[:values] || []
      else
        wf_obj[:values]&.first
      end
    end
  end
end
