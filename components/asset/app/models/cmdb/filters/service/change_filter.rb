# frozen_string_literal: true
module Cmdb
  module Filters
    module Service
    class ChangeFilter < Itil::Filters::CustomChangeFilter
      def default_filter(filter_name, _from_export = false)
        filter_name = filter_name.blank? ? :all : filter_name.to_sym
        chn_default_filter = self.class.default_field_filters
        self.name = (chn_default_filter.key?(filter_name) ? filter_name : :all).to_s
        chn_default_filter.fetch(filter_name, chn_default_filter[:all])
      end

      def definition
        super
        @definition[:updated_at] = { get_op_list(:created_at).to_sym => :created_at  , :name => :updated_at, :container => :created_at,
                                     :operator => get_op_list(:created_at) }
        @definition
      end
    end
    end
  end
end
