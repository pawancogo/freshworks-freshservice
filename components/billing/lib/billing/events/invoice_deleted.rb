# frozen_string_literal: true
class Billing::Events::InvoiceDeleted < Billing::Events::Base
  include Billing::Helper::InvoiceHelper
end
