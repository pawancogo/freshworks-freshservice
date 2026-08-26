# rubocop:disable Layout/IndentationConsistency
module Formserv
  module CentralService extend ActiveSupport::Concern
  include ::UtilityConcerns::CentralService

  def self.included(base)
    base.class_eval do
      attr_accessor :event_uuid, :central_changes, :central_v2_operation
    end
  end

  def push_to_central_v2(params = collect_properties_v2)
    self.event_uuid ||= UUIDTools::UUID.timestamp_create.hexdigest
    super(params)
  end
  end
end
# rubocop:enable Layout/IndentationConsistency
