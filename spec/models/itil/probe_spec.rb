require "spec_helper"

describe Itil::Probe do

	let(:probe) { 
		FactoryBot.create(:itil_probe, (@params || {}))
	}

	let(:config_item) {
		ci = @account.ci_types.computer.config_items.new(
			:name => Faker::Name.name,
			:author => probe
		)
		ci.save!
		ci
	}

	describe "#filter_serial_number" do

		let(:factory) { :itil_probe }

		it_should_behave_like :FilterSerialNumber

	end

	describe '#update_ci_location' do
		it 'should update associated cis location' do
      Sidekiq::Testing.inline! do
        config_item
        probe.location = Cmdb::Location.first
        probe.save!
        expect(config_item.reload.location_id).to eql(probe.location_id)
      end
		end 
	end

  describe '#trigger_kairos_schedule' do
    before(:each) do
      User.first.make_current
      @probe_obj = FactoryBot.create(:itil_probe, (@params || {}))
    end

    context 'kairos call should not be triggered' do
      it 'if all properties of send_scan_report is empty' do
        expect_any_instance_of(Itil::Probe).not_to receive(:schedule_kairos_job)
        @probe_obj.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: {report_at: '', report_day: '', reports_frequency: ''}}))
      end

      it 'if send_scan_report is enabled and no change in the properties' do
        @probe_obj.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: { is_enabled: true, report_at: '04:00', report_day: '3', reports_frequency: 'weekly'}}))
        expect_any_instance_of(Itil::Probe).not_to receive(:schedule_kairos_job)
        @probe_obj.update(last_refreshed: Time.zone.now)
      end

      it 'if only the report_user_ids is changed' do
        @probe_obj.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: { is_enabled: true, report_at: '04:00', report_day: '3', reports_frequency: 'weekly'}}))
        expect_any_instance_of(Itil::Probe).not_to receive(:schedule_kairos_job)
        @probe_obj.update(reports_configuration: HashWithIndifferentAccess.new({ reports_user_ids: [User.first.id], send_error_report: {is_enabled: true}, send_scan_report: { is_enabled: true, report_at: '04:00', report_day: '3', reports_frequency: 'weekly'}}))
      end
    end

    context 'kairos call should be triggered' do
      before(:each) do
        probe.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: {is_enabled: true, report_at: '12:00', report_day: '2', reports_frequency: 'weekly'}}))
      end

      it 'if send_scan_report is enabled for the first time' do
        probe.update(reports_configuration: nil)
        expect_any_instance_of(Itil::Probe).to receive(:schedule_kairos_job)
        probe.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: {is_enabled: true, report_at: '12:00', report_day: '2', reports_frequency: 'weekly'}}))
      end

      it 'if send_scan_report is disabled' do
        expect_any_instance_of(Itil::Probe).to receive(:schedule_kairos_job)
        probe.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: {is_enabled: false, report_at: '', report_day: '', reports_frequency: ''}}))
      end

      it 'if report_at is changed' do
        expect_any_instance_of(Itil::Probe).to receive(:schedule_kairos_job)
        probe.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: {is_enabled: true, report_at: '03:00', report_day: '0', reports_frequency: 'weekly'}}))
      end

      it 'if reports_frequency is changed' do
        expect_any_instance_of(Itil::Probe).to receive(:schedule_kairos_job)
        probe.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: {is_enabled: true, report_at: '03:00', report_day: '', reports_frequency: 'daily'}}))
      end

      it 'if report_day is changed' do
        expect_any_instance_of(Itil::Probe).to receive(:schedule_kairos_job)
        probe.update(reports_configuration: HashWithIndifferentAccess.new({ send_error_report: {is_enabled: true}, send_scan_report: {is_enabled: true, report_at: '03:00', report_day: '1', reports_frequency: 'daily'}}))
      end
    end
  end
end
