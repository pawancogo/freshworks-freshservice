# frozen_string_literal: true
class Sandbox::ReverseSync::PreparePositionMapper
  include Sandbox::ReverseSync::Helper

  attr_accessor :prod_records, :klass_name, :sandbox_records, :prod_pos_map, :sb_pos_map, :position_config

  def initialize(pd_records, sb_records = nil, klass_name = nil)
    @prod_pos_map = {}
    @sb_pos_map = {}
    @klass_name = klass_name || pd_records.first.class.name
    @position_config = RS_MODEL_CONFIG.dig(@klass_name, :position_config)
    @sandbox_records = sb_records || fetch_sandbox_records(pd_records)
    @prod_records = pd_records.select { |record| record.position.present? }
  end

  def perform
    create_prod_pos_map
    create_sb_pos_map
  end

  def fetch_sandbox_records(pd_records)
    reorder_scope = position_config[:reorder_scope] || []
    sample_record = pd_records.first
    query_hsh = reorder_scope.each_with_object({}) do |attribute, hsh|
      hsh[attribute] = transform_record_value(sample_record, attribute)
    end
    query_hsh[:account_id] = Account.current.id
    Object.const_get(klass_name).where(query_hsh).where.not(position: nil)
  end

  def create_prod_pos_map
    prod_records.each do |record|
      prod_pos_map[transform_record_value(record, record_id).to_i] = record.read_attribute(record_position)
    end
  end

  def create_sb_pos_map
    sandbox_records.each do |record|
      sb_pos_map[record.read_attribute(record_id).to_i] = record.read_attribute(record_position)
    end
  end

  def record_id
    position_config.dig(:read_attribute, :record_id)
  end

  def record_position
    position_config.dig(:read_attribute, :record_pos)
  end
end
