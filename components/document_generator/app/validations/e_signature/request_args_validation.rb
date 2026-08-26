# frozen_string_literal: true

module ESignature
  class RequestArgsValidation < ApiValidation
    include ParserUtil
    attr_accessor :attachment_id, :template_id, :email_meta, :signature_meta, :requester_note_meta

    validate  :validate_signature_limit
    validate  :validate_email_uniqueness
    validates :attachment_id, data_type: { rules: Integer, allow_nil: false}
    validates :template_id, data_type: { rules: Integer, allow_nil: false}
    validates :email_meta, required: { allow_nil: false }, data_type: { rules: Hash, allow_nil: false },
      hash: {
        title: { data_type: {rules: String}, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short } },
        subject: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } },
        message: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT } },
      }
    validates :signature_meta, required: { allow_nil: false }, data_type: { rules: Array, allow_nil: false },
      array: {
        data_type: { rules: Hash, allow_nil: false },
        hash: {
          name: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short } },
          email_address: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: false } },
        }
      }
    validates :requester_note_meta, data_type: { rules: Hash, allow_nil: false },
      hash: {
        body: { data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT } },
        from_email: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, allow_nil: false, accepted: :'valid email address' } },
        cc_emails: { data_type: { rules: Array }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, allow_nil: true, accepted: :'valid email address' } } },
        bcc_emails: { data_type: { rules: Array }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, allow_nil: true, accepted: :'valid email address' } } }
      }

    def initialize(request_params, item = nil)
      @item = item
      super(request_params, item)
      @requester_note_meta[:from_email] = extract_email(@from_email) if @from_email.present?
      @requester_note_meta[:cc_emails] = @cc_emails.map { |email| extract_email(email) } if @cc_emails.present?
      @requester_note_meta[:bcc_emails] = @bcc_emails.map { |email| extract_email(email) } if @bcc_emails.present?
    end

    def validate_signature_limit
      return unless @action.eql?('create')
      is_permitted = Metering::Helper.metering_method(:e_signature, :permitted?)
      errors.add(:signature_requests, I18n.t('js_translations.document_template.signature_limit_reached')) unless is_permitted
    end

    def validate_email_uniqueness
      return unless @action.eql?('create')
      prop = (signature_meta.all? { |signee| signee[:label].present? }) ? :label : :order
      return unless validate_same_email_for_cloned_signatures(signature_meta, prop)
      validate_distinct_emails_across_signatures(signature_meta, prop)
    end

    private

    def validate_same_email_for_cloned_signatures(signature_meta, prop)
      signers_by_prop = signature_meta.group_by { |signee| signee[prop] }
      invalid_emails_by_prop = signers_by_prop.select do |_prop, signers|
        signers.map { |s| s[:email_address] }.uniq.size > 1
      end
      if invalid_emails_by_prop.any?
        errors.add(:signature_requests, 'Cloned signatures must use the same email address')
        return false
      end
      true
    end

    def validate_distinct_emails_across_signatures(signature_meta, prop)
      email_props = signature_meta.each_with_object(Hash.new { |h, k| h[k] = [] }) do |signee_detail, hash|
        hash[signee_detail[:email_address]] << signee_detail[prop]
      end
      duplicate_email = email_props.select { |_email, props| props.uniq.size > 1 }.keys
      if duplicate_email.any?
        errors.add(:signature_requests, I18n.t('activerecord.errors.messages.email_not_unique', emails: duplicate_email.join(', ')))
        return false
      end
      true
    end
  end
end
