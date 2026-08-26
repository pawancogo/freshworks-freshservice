# frozen_string_literal: true
module Release
    class ChangeDelegator < BaseDelegator
      attr_accessor :change_id, :change_ids, :change
  
      validate :validate_item_ids, on: :associate
      validate :change_presence, on: :destroy
      validate :check_associated_change, if: -> { change }, on: :destroy
  
      def initialize(params, record)
        @release = record
        @change_display_id = params[:change_display_id]
        @item_ids = params[:item_ids]
      end
  
      private
  
      def validate_item_ids
        change_validator = association_validation(@item_ids)
        change_error(:item_ids, I18n.t('api_error_messages.release_association.change.invalid_changes', list: change_validator.validation_handler.item_ids.join(', '))) and return unless change_validator.valid?
        permissible_change_ids = change_validator.permitted_items.map(&:id)
        change_mapping_ids = Array(@release.changes_attribute_for_getter)
        valid_change_ids = permissible_change_ids - change_mapping_ids
        change_error(:item_ids, I18n.t('api_error_messages.release_association.change.already_associated')) and return if valid_change_ids.blank?
        self.change_ids = valid_change_ids
      end
  
      def change_presence
        change_validator = association_validation(@change_display_id)
        change_error(:change_display_id, I18n.t('api_error_messages.release_association.change.not_exist')) and return unless change_validator.valid?
        @change = change_validator.permitted_items.first
      end
  
      def check_associated_change
        change_exist = @release.list_changes.find_by(display_id: @change.display_id)
        change_error(:change_display_id, I18n.t('api_error_messages.release_association.change.not_associated')) and return if change_exist.blank?
        self.change_id = @change.id
      end
  
      def association_validation(change_display_ids)
        Itil::MultiAssociationValidation.new(
          items: change_display_ids,
          item_type: Itil::ApiItilConstants::ITIL_ASSOCIATION_TYPES[:change],
          item_column: :display_id,
          current_user: User.current
        )
      end
  
      def change_error(field, error)
        @errors.add(field, error.to_sym)
      end
    end
  end
  