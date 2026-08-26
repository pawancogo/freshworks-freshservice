class Sandbox::Validation::CmdbLocationHandler

  include Sandbox::Constants

  def perform_validation(model_data)
    @validation_message = {}
    validate_deletion(model_data[OPERATION_DELETED]) if model_data[OPERATION_DELETED].present?
    @validation_message
  end

  private

  def validate_deletion(data)
    deleted_location_ids = data.keys.map{|x| x.to_s.gsub(".txt", '').to_i}
    check_for_associated_cis(deleted_location_ids) if deleted_location_ids
  end

  def check_for_associated_cis(deleted_location_ids)
    current_account = Account.current
    locations = current_account.cmdb_locations
    used_locations = []
    deleted_location_ids.each do |location_id|
      location = locations.detect{|l| l.id == location_id}
      location_name = location.name
      mapped_ci_count = current_account.config_items.where(:location_id => location.subtree_ids).count
      used_locations << location_name unless mapped_ci_count.zero?
    end
    @validation_error ||= true; @validation_message[:cmdb_location] = "#{used_locations.join(',')} or its sublocations has some assets associated" if used_locations.present?
  end

end