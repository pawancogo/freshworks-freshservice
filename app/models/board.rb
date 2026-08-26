# frozen_string_literal: true
class Board < Wf::Filter
  has_many :columns, class_name: 'Board::Column', dependent: :destroy


  # Methods required for blueprint view.
  [:data_hash, :wf_order, :wf_order_type, :column_type, :wip_limit, :column_order].each do |method_name|
    define_method "#{method_name}_data" do
      data[method_name]
    end
  end

  def default_order
    'created_at'
  end

  def can_manage?(user)
    return false unless id.is_a?(Numeric) && user
    user.is_admin? or accessible.user_id == user.id
  end

  def deserialize_board_params(params)
    @column_type = deserialize_single_param(params, :column_type)
    @column_order = deserialize_single_param(params, :column_order)
    @wip_limit = deserialize_single_param(params, :wip_limit)
  end

  def deserialize_single_param(params, param_key)
    return (params[param_key] || send("default_#{param_key}")) if params.key?(param_key)
    data.present? ? data[param_key] : send("default_#{param_key}")
  end

  def serialize_board_params(params)
    params[:column_type] = column_type
    params[:column_order] = column_order
    params[:wip_limit] = wip_limit
    params
  end

  def column_type
    @column_type ||= default_column_type
  end

  def default_column_order
    []
  end

  def column_order
    @column_order ||= default_column_order
  end

  def default_wip_limit
    []
  end

  def wip_limit
    @wip_limit ||= default_wip_limit
  end

  # Have to check for sort_order in columns when we introduce new attributes in table.
  def custom_sort
    columns.any?
  end

  def default?
    false
  end

  # Used for default boards
  def translated_name
    I18n.t("boards.default.#{name}")
  end
end
