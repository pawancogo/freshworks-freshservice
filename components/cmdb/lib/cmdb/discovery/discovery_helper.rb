# frozen_string_literal: true
module Cmdb
  module Discovery
    module DiscoveryHelper
      def cloud_vm?(item)
        aws_asset?(item['Softwares'].try(:[], 'applications')) || vmware_vcenter_asset?(item)
      end

      def aws_asset?(softwares)
        return false if softwares.blank?
        softwares.any? { |hash| hash['softwareName'].downcase.include?('ec2launch') }
      end

      def vmware_vcenter_asset?(item)
        %w[model manufacturer serial_number].any? { |key| item['Device'][key].downcase.include?('vmware') if item['Device'][key].present? }
      end

      def item_id_present?(cloud_info)
        cloud_info.try(:[], 'instance_id').present?
      end

      def cloud_info_present?(cloud_info)
        cloud_info.present? && cloud_info['instance_id'].present? && cloud_info['provider'].present?
      end

      def set_item_id?(cloud_info)
        cloud_info_present?(cloud_info) && (cloud_info['provider'] != 'VMWARE_VCENTER')
      end
    end
  end
end
