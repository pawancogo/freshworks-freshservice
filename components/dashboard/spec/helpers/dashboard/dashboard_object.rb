# frozen_string_literal: true

class DashboardObject
  include ::Dashboard::Constants

  attr_accessor :id, :accessible_attributes, :widgets, :db_record
  def initialize(widgets = [])
    @id = SecureRandom.random_number(1_000_000)
    @accessible_attributes = {}
    @widgets = widgets
    @db_record = nil
  end

  def generate_random_name(length = nil)
    length ||= rand(1..10)
    charset = Array('A..Z') + Array('a'..'z')
    Array.new(length) { charset.sample }.join
  end

  def build_accessible_attributes(access_type, group_ids = nil)
    group_ids = !group_ids.is_a?(Array) && !group_ids.nil? ? [group_ids] : group_ids
    { type: access_type, group_ids: group_ids }
  end

  def set_db_record(record)
    @db_record = record
    @id = record.id if record
  end

  def add_widget(type, options = {})
    @widgets << WidgetObject.new(generate_random_name, type, options)
  end

  def get_dashboard_payload(type = :rest, visibility = {}, name = 'My Dashboard')
    widget_items = dashboard_widgets(widgets, type)
    # Do not set PK on :db payloads — random ids collide under loops / large suites (RecordNotUnique).
    if type == :db
      {widgets_attributes: widget_items, visibility: visibility, name: name}
    else
      {id: id, widgets: widget_items}.merge(accessible_attributes)
    end
  end

  def dashboard_widgets(widgets, req_type)
    widget_list = []
    widgets.each do |widget|
      widget_list << widget.construct_widget_hash(req_type)
    end
    widget_list
  end
end
