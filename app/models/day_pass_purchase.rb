class DayPassPurchase < ApplicationRecord
  include ::UtilityConcerns::CentralService

  self.primary_key = :id
  STATUS = { :success => 1, :failure => 2 } #Original plan was to introduce a few more descriptive states...
  STATUS_BY_VALUE = STATUS.invert
  
  PAID_WITH = { :credit_card => 1 }
  PAID_WITH_BY_TYPE = PAID_WITH.invert

  SOURCE_INFO = [
    [:chargebee, 1, 'Freshservice Billing'],
    [:buy_now, 2, 'actor'],
    [:auto_recharge, 3, 'Auto-recharge'],
    [:freshops, 4, 'Freshservice Support'],
    [:system, 5, 'System']
  ].deep_freeze

  SOURCE_BY_ID = Hash[SOURCE_INFO.map do |info|
    [info[1], info[0]]
  end].deep_freeze

  SOURCE_BY_NAME = Hash[SOURCE_INFO.map do |info|
    [info[0], info[1]]
  end].deep_freeze

  USER_BY_SOURCE = Hash[SOURCE_INFO.map do |info|
    [info[1], info[2]]
  end].deep_freeze

  attr_accessor :available_passes
  belongs_to_account
  belongs_to :payment, polymorphic: true
  belongs_to :user, class_name: 'User', foreign_key: 'performed_by', inverse_of: :day_pass_purchases
  central_publishable central_target: :day_pass_purchase, blueprint: DayPassPurchaseBlueprint, on: [:create]

  def success?
    status == STATUS[:success]
  end
  
  def paid_width_type
    PAID_WITH_BY_TYPE[paid_with]
  end

  def push_to_central_v2?
    success?
  end

  def collect_properties_v2(options = {})
    @actor = Enrichment::Actor.new({id: user.id, name: user.name})
    super(options)
  end
end
