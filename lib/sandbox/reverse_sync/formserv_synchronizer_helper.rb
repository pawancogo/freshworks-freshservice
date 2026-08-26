# frozen_string_literal: true
module Sandbox::ReverseSync::FormservSynchronizerHelper
  include Sandbox::ReverseSync::Helper

  def perform(args)
    @args = args
    @args[:field_data].reject! { |field| field['id'].in?(@modified_ids) }
    @prod_fields = @args[:field_data]
    delete_sb_fields

    position_computer = prepare_position_data

    @prod_fields.each do |prod_field|
      prod_field_id = prod_field['id']
      sandbox_field = @sandbox_fields.find { |field| field['id'].eql?(prod_field_id) }
      next if sandbox_field.blank? && prod_field['name'].in?(@used_names)
      Sandbox::ReverseSync::FservFieldConverge.new(prod_field, sandbox_field, @form, position_computer, RS_MODEL_CONFIG.dig(parent_form_type)).perform
    end
    @form.save!
    post_sync_callbacks
  end

  def delete_sb_fields
    @args[:deleted_record_ids].each do |field_id|
      next if @modified_ids.include?(field_id)
      @form.delete_field(field_id, false)
    end
  end

  def prepare_position_data
    position_computer = Sandbox::ReverseSync::ComputePositions.new(fetch_pos_hsh(@prod_fields), fetch_pos_hsh(@sandbox_fields), @modified_ids)
    position_computer.perform
    position_computer
  end

  def fetch_pos_hsh(fields)
    pos_hsh = {}
    fields.each do |field|
      pos_hsh[field['id']] = field['position']
    end
    pos_hsh
  end

  def collect_used_names
    used_names = @form.active_fields.map do |field|
      field.name if field.custom
    end
    used_names.delete(nil)
    used_names
  end

  def parent_form_type
    # to be defined in respective classes
  end

  def post_sync_callbacks
    # optional
  end
end
