module Cmdb::LocationsHelper

	include Itil::VendorsHelper
  # include Cmdb::CiTypesHelper
  include Itil::ConstructLocations

	def clean_empty_params(params)
    WorkspaceStrategies::Helpers::Location.fetch('permit_fields').each do |field_name|
      params[field_name] = nil if params.key?(field_name) && params[field_name].blank?
    end
  end
  def addNew
    newNodeForm = []
    newNodeForm << %(<div class='newNode'>)
    newNodeForm << %(<form id='newNodeForm' action='/cmdb/locations/create' method='post'>)
    newNodeForm << %(<input type='text' size='30' name='cmdb_location[name]' placeholder='#{I18n.t('cmdb.ci_type.name')}' />)
    newNodeForm << %(<input type='hidden' id='parent_id' name='cmdb_location[parent_id]' value=''/>)
    newNodeForm << %(</form>)
    newNodeForm << %(<div class='pull-right'>)
    newNodeForm << %(<button class='btn' onclick='fnRemove(event, this)'>#{I18n.t('cmdb.ci_type.cancel')}</button>)
    newNodeForm << %(<button class='btn btn-primary left_margin' onclick='fnSubmit()'>#{I18n.t('cmdb.ci_type.next')}</button>)
    newNodeForm << %(</div>)
    newNodeForm << %(<div class='clear'></div>)
    newNodeForm << %(</div>)
    newNodeForm << %(<div class='clear'></div>)
    newNodeForm.join.html_safe
  end

  def parent_locations_hash(locations)
    ancesty_location_by_id = {}
    ancestor_ids = Set.new
    locations.each { |location| ancestor_ids.merge(location.ancestor_ids) }
    Cmdb::Location.where(id: ancestor_ids).select(:id, :name).each do |location|
      ancesty_location_by_id[location.id] = location.name
    end
    locations.each_with_object({}) do |location, hsh|
      next if location.ancestry.nil?
      hsh[location.id] = location.ancestor_ids.map { |ancestry_id|  ancesty_location_by_id[ancestry_id] }
    end # result: {124=>["Brazil"], 125=>["America, San mateo"]}
  end
end
