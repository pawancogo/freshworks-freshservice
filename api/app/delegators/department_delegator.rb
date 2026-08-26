# frozen_string_literal: true
class DepartmentDelegator < BaseDelegator
  validate :validate_head_id, if: -> { @head_id }
  validate :validate_prime_user_id, if: -> { @prime_user_id }
  validates :custom_field, custom_field: { custom_field: {
    validatable_custom_fields: proc { Account.current.department_form_from_cache.custom_dropdown_fields },
    drop_down_choices: proc { Account.current.department_form_from_cache.custom_dropdown_field_choices.stringify_keys! },
    required_attribute: :required_for_agent
  } }

  VALIDATABLE_FIELDS = ["head_id","prime_user_id"].freeze

  def initialize(delegator_params,item = nil)
    @head_id = delegator_params[:head_id]
    @prime_user_id = delegator_params[:prime_user_id]
    check_params_set(delegator_params[:custom_fields]) if ParamsHelper.hash_like?(delegator_params[:custom_fields])
    user_ids_arr = [ @head_id, @prime_user_id ].compact
    @req_users = Account.current.users.where("id in (?)",user_ids_arr) if user_ids_arr.present?
    super(item)
  end

  def validate_head_id
    unless @req_users.detect{|user| user.id == @head_id}
     invalid_head_id(@head_id)
    end
  end

  def validate_prime_user_id
    unless @req_users.detect{|user| user.id == @prime_user_id}
      invalid_prime_user_id(@prime_user_id)
    end
  end

  private
    VALIDATABLE_FIELDS.each do |field|
      define_method "invalid_#{field}" do |invalid_value|
        errors.add(field, "invalid_#{field}", :"invalid_#{field}" => invalid_value)
      end
    end
end
