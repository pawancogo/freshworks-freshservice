# frozen_string_literal: true
module Change
  class ReviewDelegator < BaseDelegator
    attr_accessor :item

    validate :planning_field_absence, on: :create
    validate :planning_field_presence, on: [:update, :destroy]

    def initialize(record, options)
      @parent = record
      @review_id = options[:review_id] if options
      @item = @parent.change_review
      super(record)
    end

    private

    def planning_field_absence
      errors.add(:id, :duplicate_value) and return if @item.present?
      errors.add(:id, :release_not_mapped_to_change) and return unless @parent.release_id
      @item = @parent.build_change_review
    end

    def planning_field_presence
      errors.add(:id, :item_not_found) and return if @item.blank?
      errors.add(:id, :invalid_change_review) if @item.id != @review_id.to_i
    end
  end
end
