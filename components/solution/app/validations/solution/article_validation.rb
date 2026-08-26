# frozen_string_literal: true

class Solution::ArticleValidation < ApiValidation
  include AttachmentValidation
  attr_accessor :title, :description, :user_id, :status, :article_type, :tags, :folder_id, :attachments, :attachable,
                :review_date, :keywords, :cloud_attachments, :url, :language, :parent_id, :source, :template_id

  VALID_TRANSITIONS = {
    draft: [:in_review, :published],
    in_review: [:draft, :edits_suggested, :approved],
    edits_suggested: [:draft, :in_review],
    approved: [:draft, :published],
    published: [:draft]
  }.freeze

  validates :title, data_type: {
      rules: String
    },
    custom_length: {
      maximum: Solution::Constants::TITLE_MAX_LENGTH,
      minimum: Solution::Constants::TITLE_MIN_LENGTH,
      message: :too_long_too_short
    }
  validates :title, required: true, on: :create
  validates :url, data_type: { rules: String }
  validates :url, format: {with: ApiConstants::URL_REGEX, multiline: true}, if: :check_if_external?
  validates :description, data_type: { rules: String }
  validates :description, required: true, on: :create, unless: :check_if_external?
  validates :user_id, :folder_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :folder_id, required: true, on: :create
  validates :review_date, data_type: { rules: String }, date_time: { allow_blank: true, allow_nil: true }
  validates :template_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true}
  validates :status, custom_inclusion: {
    in: Solution::Article::STATUS_NAMES_BY_KEY.keys,
    detect_type: true,
    ignore_string: :allow_string_param,
  }
  validates :status, required: true, on: :create, unless: :check_if_external?
  validates :tags, data_type: {
    rules: Array,
    allow_nil: true
  },
  array: {
    data_type: {
      rules: String,
      allow_nil: true
    },
    custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING }
  }
  # validates :tags, string_rejection: { excluded_chars: [','] }

  # article_type is allowed only during creation/alteration of article in primary language
  validates :article_type, custom_inclusion: {
    in: Solution::Article::TYPE_NAMES_BY_KEY.keys,
    detect_type: true,
    ignore_string: :allow_string_param
  }
   validates :source, inclusion: { in: Solution::Article.sources, message: 'Invalid Source' }, allow_nil: true

  validate :valid_review_date?, if: -> { errors[:review_date].blank? }
  validate :valid_template_id?, if: -> { errors[:template_id].blank? && template_id.present? }
  validates :keywords, 
              data_type: 
                { rules: Array, allow_nil: true }, 
              array: 
                { data_type: { rules: String }, 
                  custom_length: 
                    {
                      minimum: Solution::Constants::KEYWORD_MIN_LENGTH, 
                      maximum: Solution::Constants::KEYWORD_MAX_LENGTH, 
                      message: :too_long_too_short
                    }
                }
  validate :valid_keywords_count?, if: -> { errors[:keywords].blank? }
  validate :valid_language?, if: -> { errors[:language].blank? }
  validates :parent_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :folder_id, required: true, on: :update, if: -> { draft_article? }
  validate :validate_status_transition, on: [:update, :send_for_approval]
  validate :validate_attachment_size

  private

    def attributes_to_be_stripped
      Solution::Constants::ARTICLE_ATTRIBUTES_TO_BE_STRIPPED
    end

    def valid_review_date?
      if !@review_date.blank? && Time.parse(@review_date).past?
        errors.add(:review_date, I18n.t("solution.error_msg.article.past_date"))
      end
    end

    def valid_keywords_count?
      if keywords && (current_count = keywords.size) && current_count > Solution::Constants::KEYWORDS_MAX_COUNT
        errors.add(:keywords, :too_long, current_count: current_count, element_type: I18n.t("solution.error_msg.article.keywords"), max_count: Solution::Constants::KEYWORDS_MAX_COUNT)
      end
    end

    def valid_language?
      return if (Account.current.kbase_multilingual_enabled? ? [nil, *Account.current.supported_languages] : [nil]).include?(language)
      errors.add(:language, :invalid_language)
    end

    def valid_template_id?
      return if Account.current.solution_article_templates.active.exists?(id: template_id)
      errors.add(:template_id, :invalid_id, id: template_id)
    end

    def check_if_external?
      url.present?
    end

    def draft_article?
      return false if status.blank?
      Solution::Article.find_by(id: @id, folder_id: Solution::Folder.drafts_folder&.id).present?
    end

    def validate_attachment_size
      return unless should_validate_attachment_size?
      return if attachment_association_handler.valid?
      errors.add(:attachments, :article_version_limit_exceeded)
    end

    def attachment_association_handler
      article = Solution::Article.find_by(id: @id)
      if Account.current.mee_article_clone?
        Articles::AttachmentAssociationHandlerV2.new(
          params: { article: article, attachments: attachments, cloud_attachments: cloud_attachments }
        )
      else
        Articles::AttachmentAssociationHandler.new(
          item: article,
          attachments: attachments,
          cloud_files: cloud_attachments
        )
      end
    end

    def should_validate_attachment_size?
      errors[:attachments].blank? && errors[:cloud_attachments].blank? && (attachments.present? || cloud_attachments.present?)
    end

    def validate_status_transition
      return unless Account.current.mee_article_lifecycle?

      article = Solution::Article.find_by(id: @id)
      current_status = status_symbol(article.status)
      new_status = status_symbol(status)

      return if new_status.blank?
      return if current_status == new_status
      return if VALID_TRANSITIONS[current_status].include?(new_status)

      errors.add(:status, :invalid_status_transition)
    end

    def status_symbol(status)
      Solution::Constants::STATUS_TOKEN_BY_KEY[status.to_i]
    end
end
