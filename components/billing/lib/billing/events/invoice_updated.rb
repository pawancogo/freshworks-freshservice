# frozen_string_literal: true
class Billing::Events::InvoiceUpdated < Billing::Events::Base
  include Billing::Helper::InvoiceHelper
end
