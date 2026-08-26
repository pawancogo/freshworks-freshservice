# frozen_string_literal: true
class Ticket::RequestItemFilterValidation
  def self.create(params)
    "Ticket::RequestItemFilterValidation::#{params[:action].classify}".constantize.new(params, nil, true)
  end

  class RequestItemFilters < FilterValidation
    include Ticket::RequestItemsConstants

    def restrict_loaner_and_bundle?
      filter.eql?('permanent_non_bundle')
    end

    def restrict_create_child?
      filter.eql?('non_create_child')
    end

    def restrict_bundle?
      filter.eql?('non_bundle')
    end
  end

  class Index < RequestItemFilters
    attr_accessor :filter, :category_id, :search_term

    validates :filter, data_type: { rules: String }, custom_inclusion: { in: ALLOWED_FILTERS }
    validates :category_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validates :search_term, data_type: { rules: String, allow_nil: false }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }

    def frequently_requested?
      filter.eql?('frequently_requested')
    end
  end

  class Category < RequestItemFilters
    attr_accessor :filter, :include, :applicable_to_workspace_id
    validates :filter, data_type: { rules: String }, custom_inclusion: { in: ALLOWED_CATEGORY_FILTERS }
    validates :include, inclusion: { in: %w[draft] }, allow_nil: true
    validates_for_account :applicable_to_workspace_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, mode: :msp

    def include_draft?
      include == 'draft'.freeze
    end

    def applicable_to_workspace_id_present?
      applicable_to_workspace_id.presence
    end
  end

  class AdditionalItem < FilterValidation
    include Ticket::RequestItemsConstants

    attr_accessor :view, :search_term

    validates :view, data_type: { rules: String }, custom_inclusion: { in: ALLOWED_ADDITIONAL_ITEMS_VIEWS }
    validates :search_term, data_type: { rules: String, allow_nil: false }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
  end
end
