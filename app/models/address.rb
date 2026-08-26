class Address < ApplicationRecord
  include Redis::OthersRedis

  self.primary_key = :id

  ADDITIONAL_INFO_ATTRIBUTES = [:phone, :state_code, :vat_number, :shipping_address]

  belongs_to :addressable, :polymorphic => true

  alias_attribute :line1, :address1
  alias_attribute :line2, :address2
  alias_attribute :zipcode, :zip

  belongs_to_account
  
  validates :state, :zip, :first_name, :last_name, :address1, :city, :country, presence: true, unless: :skip_validation?
  xss_sanitize :only => [:first_name, :last_name, :address1, :address2, :country, :state, :city, :zip], :plain_sanitizer => [:first_name, :last_name, :address1, :address2, :country, :state, :city, :zip]

  nilify_blanks only: [:address1, :address2, :city, :state, :country, :zip]
  after_commit :delete_redis_key, on: :update

  def humanize
    "#{first_name} #{last_name} \n#{address1} #{address2} \n#{state} #{city} \n#{country} #{zip}"
  end
  
  
  def self.required_fields
    [:state, :zip, :first_name, :last_name,:address1, :city, :country]
  end

  def skip_validation?
  	[Itil::Vendor, Cmdb::Location, Subscription].any? { |k| addressable.instance_of?(k) }
  end

  ADDITIONAL_INFO_ATTRIBUTES.each do|key|
    define_method "#{key}" do
      additional_info["#{key}"]
    end

    define_method "#{key}=" do |value|
      data = additional_info
      data["#{key}"] = value
      self.additional_info = data
    end
  end

  def additional_info
    read_attribute(:additional_info) || {}
  end

  private
    def delete_redis_key
      remove_others_redis_key(Redis::RedisKeys::CARD_FAILURE_COUNT % {account_id: account_id})
    end
end