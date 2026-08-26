class Authorization < ApplicationRecord
  
  self.primary_key = :id
  
  belongs_to_account
  belongs_to :user

  before_validation :set_account_id

  validates_presence_of :user_id, :uid, :provider, :account_id
  validates_uniqueness_of :uid, :scope => [:provider , :account_id]

  xss_sanitize only: [:uid, :provider], plain_sanitizer: [:uid, :provider]

  FRESHID_TOKENS_LIST = %i( refresh_token access_token )
  def freshid_tokens
    @freshid_tokens ||= begin
      val = read_attribute(:freshid_tokens) || {}
      return val.symbolize_keys! unless val.is_a?(String)
      JSON.parse(val).symbolize_keys!
    end
  end

  def freshid_tokens=(value)
    write_attribute(:freshid_tokens, value && value.to_json )
    @freshid_tokens = nil
  end

  FRESHID_TOKENS_LIST.each do |token|
    # token getter.
    define_method(token) do
      freshid_tokens[token]
    end
    # token setter.
    define_method("#{token}=") do |value|
      tokens = freshid_tokens
      tokens[token] = value
      self.freshid_tokens = tokens
    end
  end

  def self.find_from_hash(hash, account_id)
    find_by(provider: hash['provider'], uid: hash['uid'], account_id: account_id)
  end

  private
    # hack to set account_id during sign-up while creating authorizatoin entry
    def set_account_id
      self.account_id ||= self.user.account_id
    end
end
