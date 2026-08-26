# frozen_string_literal: true
module Itil::WorkflowWebrequestCentralMethods
  include Itil::WorkflowNodeCentralMethods
  WEBREQUEST_FIELDS = %I(headers auth_key auth_value)
  WEBREQUEST_AUTH_KEYS = %I(auth_type auth_key auth_value)
  WEBREQUEST_ATTRS_NEW = %I(request_type url auth_type auth_key auth_value headers osr_config params credential_id)

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/AbcSize, Metrics/CyclomaticComplexity
  def build_webrequest_changes(node_changes)
    request_type = node_changes.dig(1, :request_type)
    changes = {}
    WEBREQUEST_ATTRS_NEW.each do |item|
      next if [Va::Webhook::Constants::REQUEST_TYPE_INVERT['get'], Va::Webhook::Constants::REQUEST_TYPE_INVERT['delete']].include?(request_type) && item == :params
      if item == :osr_config
        old_value = node_changes.dig(0, :osr_config, :name)
        new_value = node_changes.dig(1, :osr_config, :name)
      elsif item == :credential_id
        old_value = node_changes.dig(0, :credential_display_name)
        new_value = node_changes.dig(1, :credential_display_name)
      else
        old_value = WEBREQUEST_AUTH_KEYS.include?(item) ? node_changes.dig(0, :authentication, item) : node_changes.dig(0, item)
        new_value = WEBREQUEST_AUTH_KEYS.include?(item) ? node_changes.dig(1, :authentication, item) : node_changes.dig(1, item)
      end
      if WEBREQUEST_FIELDS.include?(item)
        if item == :headers && old_value.present? && !new_value.present?
          changes[item] = old_value.present?
        else
          changes[item] = (old_value != new_value) ? (new_value.present?) : false
        end
      else
        changes[item] = [old_value, new_value]
      end
    end
    changes
  end
  # rubocop:enable Metrics/PerceivedComplexity, Metrics/AbcSize, Metrics/CyclomaticComplexity
end
