# frozen_string_literal: true
class OlaPoliciesReorderDelegator < BaseDelegator
  attr_accessor :list_of_ids_in_reorder_list, :list_of_positions_in_reorder_list, :list_of_ids_in_initial_list, :list_of_positions_in_initial_list

  def initialize(delegator_params)
    # @all_policies_from_db = all_policies_from_db
    reorderlist = delegator_params[:reorderlist]
    initial_items_position = delegator_params[:initial_items_position]
    @list_of_ids_in_reorder_list = reorderlist.keys
    @list_of_positions_in_reorder_list = reorderlist.values
    @list_of_ids_in_initial_list = initial_items_position.keys
    @list_of_positions_in_initial_list = initial_items_position.values
    super(nil)
  end

  validates :list_of_ids_in_reorder_list, :list_of_ids_in_initial_list, array: { data_type: { rules: String, required: true } }, required: true
  validates :list_of_positions_in_reorder_list, :list_of_positions_in_initial_list, array: { data_type: { rules: Integer, required: true } }, required: true
  # Commenting this code to extensively check for re-order params for now.
  # With our TA, we had words that when this APIs get error in future in race-conditions or when APIs are made public,
  # these validtions should be un-commented and realted test-cases & related code in OlaPoliciesReorderDelegatorTest, ApiOlaPoliciesControllerTest, error_messages.yml
  # validate :given_ids_against_db
  # validate :given_positions_against_db
  #
  # def given_ids_against_db
  #   list_of_integer_ids_in_reorder_list = list_of_ids_in_reorder_list.map(&:to_i)
  #
  #   list_of_integer_ids_in_db = @all_policies_from_db.map(&:id)
  #   missing_ids = list_of_integer_ids_in_db - list_of_integer_ids_in_reorder_list
  #   errors.add(:id, message: :ola_missing_ids_in_reorder_params, missing_ids: missing_ids) if missing_ids.any?
  #
  #   invalid_ids = list_of_integer_ids_in_reorder_list - list_of_integer_ids_in_db
  #   errors.add(:id, message: :ola_invalid_ids_in_reorder_params, invalid_ids: invalid_ids) if invalid_ids.any?
  # end
  #
  # def given_positions_against_db
  #   list_of_positions_in_db = @all_policies_from_db.map(&:position)
  #   duplicate_positions = list_of_positions_in_reorder_list.find_all { |val|
  #     list_of_positions_in_reorder_list.rindex(val) != list_of_positions_in_reorder_list.index(val) }.uniq
  #   errors.add(:id, message: :ola_duplicate_positions_passed_in_reorder_params, duplicate_positions: duplicate_positions) if duplicate_positions.any?
  #
  #   missing_positions = list_of_positions_in_db - list_of_positions_in_reorder_list
  #   errors.add(:id, message: :ola_missing_positions_in_reorder_params, missing_positions: missing_positions) if missing_positions.any?
  #
  #   invalid_positions = list_of_positions_in_reorder_list - list_of_positions_in_db
  #   errors.add(:id, message: :ola_invalid_positions_in_reorder_params, invalid_positions: invalid_positions) if invalid_positions.any?
  # end
end
