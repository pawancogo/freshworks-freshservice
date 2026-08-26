# frozen_string_literal: true

module Ams
  class Alert
    ALERT_ATTRS = %w(resource metric_name metric_value node severity state additional_info subject tags integration_name integration_id
     id description created_at occurrence_time acknowledged_by).freeze
    attr_reader(*ALERT_ATTRS)
    # adding alias attribute for tags as alert tags to distinguish between ticket tags and alert tags in wf_automation_definition for condition
    alias_attribute :alert_tags, :tags

    def initialize(alert_hash)
      alert_hash.each do |key, value|
        instance_variable_set(:"@#{key}", value)
      end
    end

    def self.instance
      new({})
    end

    def acknowledged
      # to avoid fetching user
      !!@acknowledged_by
    end
    alias_method :acknowledged?, :acknowledged

    def acknowledged_by
      return @acknowledged_by_user if defined?(@acknowledged_by_user)

      @acknowledged_by_user = User.find_by(id: @acknowledged_by)
    end

    def acknowledged_by_id
      @acknowledged_by
    end

    def to_liquid
      @liquid_drop ||= AlertDrop.new(self)
    end
  end
end
