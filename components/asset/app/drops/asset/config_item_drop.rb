# frozen_string_literal: true
class Asset::ConfigItemDrop < BaseDrop

  self.liquid_attributes += [:name]
  include CurrencyMethods
  include Cmdb::CmdbConstants
  include Cmdb::CmdbHelper

  PRODUCT_LABEL = 'product'
  VENDOR_LABEL = 'vendor'
  DOMAIN_LABEL = 'domain'
  STATE_LABEL = 'asset_state'
  REGION_LABEL = 'region'
  AWS_ACCOUNT_LABEL = 'account'

  def initialize(source)
    super source
  end

  delegate :display_id, :workspace_id, :name, :description, :location_name, :ci_type_name,
          :department_name, :agent_name, :managed_by_email, :requester, :used_by_email,
          :asset_tag, :group_name, :health_name, to: :source

  delegate :workspace, to: :source

  alias_method :id, :display_id
  alias_method :asset_type_name, :ci_type_name
  alias_method :company_name, :department_name
  alias_method :managed_by_name, :agent_name

  def impact
    @source.business_impact
  end

  def used_by_name
    @source.used_by
  end
  alias used_by used_by_name

  def cost
    return nil if [CI_TYPES[:cloud], CI_TYPES[:hardware], CI_TYPES[:software], CI_TYPES[:services]].exclude? @source.roots_ref_id

    if [CI_TYPES[:cloud], CI_TYPES[:hardware], CI_TYPES[:software]].include? @source.roots_ref_id
      table, column = ["cmdb_ci_level_0_field", "decimal_ci_01"]
    else
      source_type = Cmdb::CiType.find_from_cache({id: @source.ci_type_id}, true)
      table, column = ["cmdb_ci_level_1_field", "decimal_ci_02"] if source_type && source_type.ref_id.to_s.starts_with?(CI_TYPES[:business_service].to_s.sub!(/[0]+$/,''))
    end

    cost = (table.nil? || !@source.send(table)) ? nil : @source.send(table).send(column)
    cost.nil? ? cost : cost_currency(cost)
  end

  def created_at
    in_user_time_zone(@source.created_at)
  end

  def created_at_iso
    date_in_iso(@source.created_at)
  end

  def end_of_life
    in_user_time_zone(@source.end_of_life, :short_day_with_week)
  end

  def end_of_life_iso
    date_in_iso(@source.end_of_life)
  end

  def updated_at
    in_user_time_zone(@source.updated_at)
  end

  def updated_at_iso
    date_in_iso(@source.updated_at)
  end

  def created_by_source
    @source.created_by_source
  end

  def last_updated_by_source
    @source.last_updated_by_source
  end

  def created_by_user
    @source.created_user_name
  end

  def last_updated_by_user
    @source.last_updated_user_name
  end

  def asset_sources
    @source.source_labels
  end

  # added these methods as existing methods don't work in non-english languages
  def _product_name
    @product_name ||= @source.product_name
  end

  def _vendor_name
    @vendor_name ||= @source.vendor_name
  end

  def product_name
    return @product[:name] if @product.present? && @product[:id] == before_method(PRODUCT_LABEL)
    @product = {}
    @product[:id] = before_method(PRODUCT_LABEL)
    @product[:name] = ( @product[:id].present? ? Itil::Product.find(@product[:id]).try(:name) : nil )
  end

  def vendor_name
    return @vendor[:name] if @vendor.present? && @vendor[:id] == before_method(VENDOR_LABEL)
    @vendor = {}
    @vendor[:id] = before_method(VENDOR_LABEL)
    @vendor[:name] = ( @vendor[:id].present? ? Itil::Vendor.find(@vendor[:id]).try(:name) : nil )
  end

  def domain_name
    return @domain[:name] if @domain.present? && @domain[:id] == before_method(DOMAIN_LABEL)
    @domain = {}
    @domain[:id] = before_method(DOMAIN_LABEL)
    @domain[:name] = ( @domain[:id].present? ? Itil::Domain.find(@domain[:id]).try(:name) : nil )
  end

  def asset_state_name
    return @state[:name] if @state.present? && @state[:id] == before_method(STATE_LABEL)
    @state = {}
    @state[:id] = before_method(STATE_LABEL)
    @state[:name] = ( @state[:id].present? ? Cmdb::CiTypeFieldValues.find_by(state_id: @state[:id]).try(:name) : nil )
  end

  def account_name
    return @aws_account[:name] if @aws_account.present? && @aws_account[:id] == before_method(AWS_ACCOUNT_LABEL)
    @aws_account = {}
    @aws_account[:id] = before_method(AWS_ACCOUNT_LABEL)
    @aws_account[:name] = ( @aws_account[:id].present? ? Account.current.aws_accounts.find_by(id: @aws_account[:id]).try(:name) : nil )
  end

  def region_name
    Itil::AwsConstants::REGION_NAMES_BY_ID[before_method(REGION_LABEL)]
  end

  def before_method(method)
    custom_field_value = @source.custom_field({name: @source.level_fields_placeholder_hash[method]})
    field_name = @source.level_fields_placeholder_hash[method]
    field = Account.current.ci_type_fields_from_cache.detect { |f| f.name == field_name } if field_name && field_name.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup'])
    date_field_value = @source.custom_field({name: @source.level_fields_placeholder_hash[method[0..method.rindex('_') - 1]]}) if method.ends_with?('_iso')
    if custom_field_value.is_a?(Time)
      in_user_time_zone(custom_field_value)
    elsif date_field_value
      date_in_iso(date_field_value)
    elsif field.respond_to?(:field_type) && field.field_type == 'custom_lookup'
      get_value_by_lookup_field(field, custom_field_value)&.dig(:value)
    else
      custom_field_value
    end
  end
end
