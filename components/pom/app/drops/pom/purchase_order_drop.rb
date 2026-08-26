class Pom::PurchaseOrderDrop < BaseDrop
  def initialize(source)
    super source
  end

  def name
    @source.name
  end

  def id
    @source.display_id
  end

  def po_number
    @source.po_number
  end

  def expected_delivery_date
    in_user_time_zone(@source.expected_delivery_date, :short_account_date)
  end

  def url
    host, protocol = resolved_host_and_protocol(
      fallback_host: get_portal_host,
      fallback_protocol: get_portal_protocol
    )
    "#{protocol}://#{host}/a/purchase_orders/#{@source.display_id}"
  end

  def po_owner
    @source.user.name
  end

  def ordered_date
    in_user_time_zone(@source.created_at, :short_account_date)
  end

  def received_date
    in_user_time_zone(@source.updated_at, :short_account_date)
  end

  def vendor
    @source.vendor.name
  end

  def department
    @source.department.try(:name)
  end

  def total_cost
    @source.total_cost
  end

  def before_method(method)
    custom_field_value = @source.custom_fields["#{method}"]
    if custom_field_value
      return in_user_time_zone(custom_field_value) if custom_field_value.is_a?(Time)
      custom_field_value
    else
      super
    end
  end
end
