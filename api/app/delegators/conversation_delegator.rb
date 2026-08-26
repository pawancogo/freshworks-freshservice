class ConversationDelegator < BaseDelegator

  include ParserUtil
  include Conversations::Email

  attr_accessor :email_config_id, :kbase_email_included

  validate :verify_user, if: -> { user_id }
  validate :validate_agent_emails, if: -> { note? && to_emails.present? && attr_changed?('to_emails', schema_less_note) }
  validate :validate_from_email, if: :set_email_config?
  validate :validate_kbase_email, if: -> { email_conversation? }
  validate :validate_dates, if: -> { (@action.eql?('create') || @action.eql?('reply')) && (created_at || updated_at) }

  def initialize(record, params = {}, ticket = nil, action = nil)
    @req_params = params
    @ticket = ticket
    @action = action
    super(record)
  end
  def validate_agent_emails
    return if private_note_reply
    emails = to_emails.map { |e| extract_email(e) }
    invalid_emails = emails - Account.current.agents_details_from_cache.map { |x| x.email }
    errors.add(:notify_emails, :invalid_agent_emails, invalid_emails: invalid_emails.join(', ')) unless invalid_emails.empty?
  end

  def validate_from_email
  	email_config = scoper.where(reply_email: extract_email(from_email), active: true).first
    if email_config
      self.email_config_id = email_config.id
    else
      errors.add(:from_email, message: :"can't be blank")
    end
  end

  def scoper
    WorkspaceStrategies::Scoper::Base.new(mod: :all_email_configs, workspace: @ticket.workspace).call
  end

  def verify_user
    user = Account.current.all_users.select(:id).find_by(id: user_id) if user_id
    errors.add(:user_id, message: :"can't be blank") unless user
  end

  def validate_dates
    [:created_at, :updated_at].each do |field|
      errors.add(field, :gt_ticket_created_at) if @req_params[field.to_s] && invalid_timestamp?(@ticket.created_at, @req_params[field.to_s])
    end
    # while creating backdated notes/replies set created_at = updated_at in case created_at is not sent in the request and updated_at is sent
    self.created_at = @req_params['updated_at'] if !errors.include?(:created_at) && !errors.include?(:updated_at) && !@req_params['created_at'] && @req_params['updated_at']
  end

  def validate_kbase_email
    kbase_email = Account.current.kbase_email
    return unless @req_params.slice(*[:to_emails, :cc_emails, :bcc_emails]).values.flatten.include?(kbase_email)
    bcc_emails.delete(kbase_email) if bcc_emails.present?
    cc_emails.delete(kbase_email) if cc_emails.present?
    @kbase_email_included = true
  end

  def invalid_timestamp?(time_a, time_b = Time.zone.now)
    time_a.to_time.utc > time_b.to_time.utc
  end

  private

  def set_email_config?
    (email_conversation? || private_note_reply) && from_email.present? && attr_changed?('from_email', schema_less_note)
  end
end
