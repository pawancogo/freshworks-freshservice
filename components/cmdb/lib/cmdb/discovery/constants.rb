module Cmdb
  module Discovery
    module Constants
      PROBE_DISCOVERY_TYPE = 'probe'
      AGENT_DISCOVERY_TYPE = 'agent'
      DISCOVERY_TOOLS = [ PROBE_DISCOVERY_TYPE, AGENT_DISCOVERY_TYPE ]
      REGISTRATION_KEY_SECRET = { probe: "9100e1c7-3185-4eef-aef4-88842ee2f771", agent: "d017ab12-9466-49cc-9ccc-fe971a6d5c53" }.freeze # TO-DO: To be removed on removal of discovery_registration_secret_v2 flag
      INSTALLERS = { 'windows' => 'msi', 'linux' => 'tar.gz', 'mac' => 'tar.gz' }.freeze
      LINUX_INSTALLER_SCRIPT = "agent/FS-Linux-Agent.py"
      PROBE_EMAIL_REPORTS_FOLDER = 'probe_email_reports'
      PROBE_LOG_DUMP_FOLDER = 'probe_log_dump'
      PROBE_LOG_FILES = {
        device_errors: 'device_errors_log.json',
        agent_tasks: 'agent_tasks_log.json'
      }
      DISCOVERY_PROBE_REPORT_FILES = %w(summary.json device_errors.csv domain_summary.csv iprange_summary.csv)
      SCCM_PROBE_REPORT_FILES = DISCOVERY_PROBE_REPORT_FILES - %w(domain_summary.csv iprange_summary.csv)
      SW_DISCOVERY_UNSUPPORTED_LINUX_OS = ["linux", "centos", "ubuntu", "debian", "fedora", "opensuse", "red hat", "kali", "oracle", "xenserver", "elementary os"].freeze
      APP_INS_MAX_RETRIES = 1

      PROBE_MAX_REPORTS_USERS = 10
      PROBE_REPORT_VERSION = Gem::Version.new('4.14.0')

      PROBE_DISC_DOMAIN_VERSION = Gem::Version.new('5.0.0')
      AGENT_DISC_DOMAIN_VERSION = Gem::Version.new('3.0.0')

      SCAN_AGENT_EXCEPTION_IGNORE_LIST = ["System.IO.FileNotFoundException"]
      TEXT_FIELD_MAX_LENGTH = 255
      SOFTWARE_INSTALLATION_DATE_FORMAT = '%Y%m%d'.freeze
      MAX_OID_VERSION = 10
      MIN_OID_VERSION = 2

      CLOUD_DISCOVERY_APPS = { 'AZURE' => { display_name: 'Azure Cloud Discovery', name: 'azure_cloud_discovery' }, 'AWS' => { display_name: 'AWS Cloud Discovery', name: 'aws_cloud_discovery' }, 'VMWARE_VCENTER' => { display_name: 'VMware VCenter Cloud Discovery', name: 'vmware_vcenter_cloud_discovery'  } }.freeze

      # the paths will be appended with the account ID and UUID
      PROBE_ASSET_PAYLOAD_PATH = 'probe/asset_payload'
      PROBE_USER_PAYLOAD_PATH = 'probe/user_payload'
      SCAN_AGENT_ASSET_PAYLOAD_PATH = 'agent/asset_payload'

      REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS = {
        probe: :probe_reg_key_regenerated_epoch,
        windows_agent: :windows_agent_reg_key_regenerated_epoch
      }
    end
  end
end