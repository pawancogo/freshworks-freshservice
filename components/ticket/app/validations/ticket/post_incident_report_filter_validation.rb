# frozen_string_literal: true
module Ticket
  class PostIncidentReportFilterValidation < FilterValidation
    attr_accessor :filter, :query_hash, :only, :order_by

    validates :filter, custom_inclusion: { in: Ticket::PostIncidentReport::FilterConstants::DEFAULT_VISIBLE_PIR_FILTERS }
    validates :only, data_type: { rules: String }, custom_inclusion: { in: Ticket::PostIncidentReport::FilterConstants::PIR_VIEW_ONLY_TYPES }
    validates :order_by, custom_inclusion: { in: Ticket::PostIncidentReport::FilterConstants::PIR_ORDER_BY }
  end
end
