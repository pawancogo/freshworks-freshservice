# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/ticket/spec/helpers/ticket/archival_helper.rb')

describe Helpdesk::ExportArchivedBatchDataWorker do
  include TicketHelper
  include GroupHelper
  include Export::Util
  include Ticket::ArchivalHelper

  setup :activate_authlogic

  before do
    @account.make_current
    @account.reload
    login_admin unless current_user
  end

  before_all do
    @account = Account.current
    @account.data_exports.destroy_all
    @account.reload
    @account.make_current
  end

  # it 'should start archived data export' do
  #   @current_account = @account
  #   @current_account.reload
  #   @data_export = current_account.data_exports.new(user_id: current_user.try(:id), source: DataExport::EXPORT_TYPE[:archived_backup])
  #   @data_export.save
  #   allow_any_instance_of(Helpdesk::ExportBatchDataWorker).to receive(:completed_all_batches?).and_return(true)
  #   allow_any_instance_of(Helpdesk::ExportArchivedBatchDataWorker).to receive(:read_and_write_data_from_url).and_return(stub_archived_url_response)
  #   export_params = {is_archived: true, data_export_id: @data_export.id, batch_size: 1, batch: 1,  email: current_user.email, entity_type: 'archived_tickets'}
  #   Helpdesk::ExportArchivedBatchDataWorker.new(export_params).export_data
  #   xml_data = CloudAdapter::Storage.read("#{@account.id}/Archived_tickets1_0.xml", S3_CONFIG[:bucket], {region: PodConfig['GLOBAL_REGION']})
  #   json_ticket = Hash.from_trusted_xml(xml_data)['helpdesk_archived_tickets']
  #   expect(json_ticket.length).to eq(1)
  # end

  private

  def stub_archived_url_response
    i = 0
    entity_type = 'archived_tickets'
    xml_condition = {recent_notes: TicketConstants::RECENT_NOTES_COUNT}
    archived_data = []
    test_tkt = create_ticket({status: 5, requester_id: current_user.id})
    tkt_id = test_tkt.id
    stub_archived_lego_record(tkt_id)
    arch_ticket = Helpdesk::Archived::Ticket.load_archived_associations(test_tkt.display_id)
    archived_data << arch_ticket
    xml_output = archived_data.to_xml(xml_condition)
    write_to_file("#{entity_type.capitalize}1_#{i}.xml", xml_output)
    i += 1
    send("update_#{entity_type.to_s.singularize}_batch_status", 1, DataExport::EXPORT_BATCH_STATUS[:completed])
    update_entity_status(entity_type.capitalize, 1, (i - 1))
    true
  end

  def write_to_file(filename, res_data)
    @out_dir ||= "#{Rails.root}/tmp/#{@account.id}"
    FileUtils.mkdir_p(@out_dir) unless File.exist?(@out_dir)
    file_path = File.join(@out_dir, filename)
    File.open(file_path, 'w') { |f| f.write(res_data) }
    s3_path = "#{@account.id}/#{file_path.split("/").last}"
    upload_in_s3(file_path, s3_path)
  end

  def update_entity_status(module_name, batch_itr, offset)
    load_archived_export
    status_key = batch_redis_key(module_name, batch_itr)
    BaseRedis::SpamWatcher.add_to_hash(archived_file_key, status_key, offset)
  end
end
